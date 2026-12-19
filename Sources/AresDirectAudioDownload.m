#import "AresDirectAudioDownload.h"
#import "AresDirectAudioPolicy.h"
#include "AresTransferBudget.h"
#import "AresAudioExport.h"
#import "AresRuntime.h"
#import "AresMediaOperationLease.h"
#import "AresMediaTransport.h"
#import "AresMediaStream.h"
#import "AresHost.h"
#import <objc/runtime.h>
static char SessionKey;
static NSHashTable *activeDownloads;
static BOOL backgroundEnabled;
static NSString *const ErrorDomain=@"AresVK.DirectAudio";
static NSError *Failure(NSString *message){return [NSError errorWithDomain:ErrorDomain code:1 userInfo:@{NSLocalizedDescriptionKey:message}];}
@interface AresDirectAudioSession:NSObject<AresMediaStreamDelegate>
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,strong) AresMediaOperationLease *lease;
@property(nonatomic,weak) UIAlertController *progress;
@property(nonatomic,strong) NSURLSession *network;
@property(nonatomic,strong) NSURLSessionDataTask *task;
@property(nonatomic,strong) NSURL *temporaryDirectory;
@property(nonatomic,strong) NSURL *downloaded;
@property(nonatomic,strong) NSURL *sourceURL;
@property(nonatomic) unsigned attempts;
@property(nonatomic) double lastProgressTime,lastCapacityCheck;
@property(nonatomic,strong) id inactiveObserver;
@property(nonatomic,copy) NSString *trackName;
@property(nonatomic) AresAudioKind kind;
@property(nonatomic,copy) BOOL (^eligible)(void);
@property(nonatomic,strong) NSError *failure;
@property(nonatomic) BOOL finished,exporting,allowsBackground,waitingForForeground;
@property(nonatomic) UIBackgroundTaskIdentifier backgroundTask;
@property(nonatomic,strong) id foregroundObserver;
- (void)cancel;
- (void)start:(NSURL *)url;
- (void)beginAttempt;
- (void)endBackgroundAllowance;
- (void)presentDownloaded;
- (void)stopBackgroundSupport;
- (BOOL)eligibleNow;
@end
@implementation AresDirectAudioSession
- (instancetype)init{
    if((self=[super init]))_backgroundTask=UIBackgroundTaskInvalid;
    return self;
}
- (void)dealloc{
    if(_foregroundObserver)[NSNotificationCenter.defaultCenter removeObserver:_foregroundObserver];
    if(_inactiveObserver)[NSNotificationCenter.defaultCenter removeObserver:_inactiveObserver];
    UIBackgroundTaskIdentifier task=_backgroundTask;
    if(task!=UIBackgroundTaskInvalid){
        if(NSThread.isMainThread)[UIApplication.sharedApplication endBackgroundTask:task];
        else dispatch_async(dispatch_get_main_queue(),^{[UIApplication.sharedApplication endBackgroundTask:task];});
    }
    if(_temporaryDirectory)[NSFileManager.defaultManager removeItemAtURL:_temporaryDirectory error:nil];
}
- (void)endBackgroundAllowance{
    UIBackgroundTaskIdentifier task=self.backgroundTask;self.backgroundTask=UIBackgroundTaskInvalid;
    if(task!=UIBackgroundTaskInvalid)[UIApplication.sharedApplication endBackgroundTask:task];
}
- (void)clearForegroundWait{
    self.waitingForForeground=NO;
    if(self.foregroundObserver){[NSNotificationCenter.defaultCenter removeObserver:self.foregroundObserver];self.foregroundObserver=nil;}
}
- (void)stopBackgroundSupport{
    self.allowsBackground=NO;
    if(self.waitingForForeground){[self finishError:nil];return;}
    [self endBackgroundAllowance];
    if(UIApplication.sharedApplication.applicationState==UIApplicationStateBackground)[self cancel];
}
- (void)clean{
    [self clearForegroundWait];[self endBackgroundAllowance];
    if(self.inactiveObserver){[NSNotificationCenter.defaultCenter removeObserver:self.inactiveObserver];self.inactiveObserver=nil;}
    self.sourceURL=nil;self.eligible=nil;
    if(self.temporaryDirectory)[NSFileManager.defaultManager removeItemAtURL:self.temporaryDirectory error:nil];
    self.temporaryDirectory=nil;self.downloaded=nil;
    UIViewController *p=self.presenter;
    if(p && objc_getAssociatedObject(p,&SessionKey)==self)objc_setAssociatedObject(p,&SessionKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [activeDownloads removeObject:self];[self.lease releaseReservation];self.lease=nil;
}
- (void)showError:(NSError *)error{
    UIViewController *p=self.presenter;
    if(!error || !p.viewIfLoaded.window || p.presentedViewController || p.isBeingDismissed)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Не удалось скачать" message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]];[p presentViewController:a animated:YES completion:nil];
}
- (void)afterProgress:(void (^)(void))action{
    UIAlertController *alert=self.progress;self.progress=nil;
    if(alert.presentingViewController && !alert.isBeingDismissed){[alert dismissViewControllerAnimated:YES completion:action];return;}
    dispatch_async(dispatch_get_main_queue(),action);
}
- (void)finishError:(NSError *)error{
    if(self.finished)return;self.finished=YES;
    [self.network invalidateAndCancel];self.network=nil;self.task=nil;
    [self clearForegroundWait];[self endBackgroundAllowance];
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        UIAlertController *alert=self.progress;self.progress=nil;
        if(alert.presentingViewController && !alert.isBeingDismissed)[alert dismissViewControllerAnimated:NO completion:nil];
        [self clean];return;
    }
    [self afterProgress:^{[self clean];[self showError:error];}];
}
- (void)cancel{if(self.exporting)AresCancelPendingAudioExport(self.presenter);else [self finishError:nil];}
- (BOOL)eligibleNow{
    return !self.finished && AresVerifiedHost() && self.presenter.viewIfLoaded.window &&
        !self.presenter.isBeingDismissed && self.eligible && self.eligible();
}
- (void)start:(NSURL *)url{
    UIViewController *p=self.presenter;
    NSString *title=self.kind==AresAudioKindVoice?@"Загрузка голосового сообщения":
        self.kind==AresAudioKindClip?@"Загрузка аудио клипа":@"Загрузка музыки";
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:@"Подготовка аудиофайла…" preferredStyle:UIAlertControllerStyleAlert];
    __weak AresDirectAudioSession *weak=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action){[weak cancel];}]];
    self.progress=a;self.sourceURL=url;
    self.inactiveObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        AresDirectAudioSession *session=weak;
        if(session && !session.allowsBackground)[session cancel];
    }];
    self.allowsBackground=backgroundEnabled && self.kind==AresAudioKindMusic;
    if(self.allowsBackground){
        self.backgroundTask=[UIApplication.sharedApplication beginBackgroundTaskWithName:@"AresVK.MediaDownload" expirationHandler:^{
            AresDirectAudioSession *session=weak;if(!session)return;
            if(session.exporting){[session cancel];[session endBackgroundAllowance];return;}
            [session finishError:Failure(@"Время фоновой загрузки истекло.")];
        }];
        if(self.backgroundTask==UIBackgroundTaskInvalid)self.allowsBackground=NO;
    }
    [p presentViewController:a animated:YES completion:^{if(!self.finished)[self beginAttempt];}];
}
- (void)beginAttempt{
    if(self.finished || self.task || self.attempts>=2 || !self.sourceURL)return;
    if(![self eligibleNow] || !self.progress || self.presenter.presentedViewController!=self.progress || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
        [self finishError:nil];return;
    }
    self.attempts++;self.failure=nil;self.lastProgressTime=0;self.lastCapacityCheck=0;
    NSMutableURLRequest *request=AresMediaGETRequest(self.sourceURL);
    if(!request){[self finishError:Failure(@"Источник аудио изменился.")];return;}
    NSURLSessionConfiguration *cfg=AresMediaSessionConfiguration(600);
    NSURL *source=self.sourceURL;AresAudioKind kind=self.kind;
    self.network=AresMediaStreamSession(cfg,[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES],AresAudioKindLimit(kind),^BOOL(NSHTTPURLResponse *response){
        return AresAudioResponseForKind(response,source,kind);
    },self,dispatch_get_main_queue());
    self.task=[self.network dataTaskWithRequest:request];
    [self.task resume];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler{
    if(self.finished || task!=self.task){completionHandler(nil);return;}
    // Do not follow redirects or transfer an address/token to another host.
    self.failure=Failure(@"Сервер перенаправляет загрузку. Этот источник пока не поддерживается.");completionHandler(nil);
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition,NSURLCredential *))completionHandler{
    if(self.finished || task!=self.task){completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);return;}
    if([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust])completionHandler(NSURLSessionAuthChallengePerformDefaultHandling,nil);
    else completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);
}
- (void)mediaSession:(NSURLSession *)session task:(NSURLSessionTask *)task received:(int64_t)bytesWritten total:(int64_t)total expected:(int64_t)expected{
    if(self.finished || self.failure || task!=self.task)return;
    if(total<0 || !AresTransferCapacityEnough(UINT64_MAX,(uint64_t)total,expected,AresAudioKindLimit(self.kind),2,0)){
        self.failure=Failure(@"Аудиофайл слишком велик.");[task cancel];return;
    }
    if(!AresAudioResponseForKind((NSHTTPURLResponse *)task.response,self.sourceURL,self.kind)){
        self.failure=Failure(@"Сервер не предоставил обычный аудиофайл.");[task cancel];return;
    }
    double now=NSProcessInfo.processInfo.systemUptime;
    if(!AresAudioProgressDue(self.lastProgressTime,now,expected>0 && total>=expected))return;
    // Sample at most once per second; already-written bytes are not charged twice.
    if(self.lastCapacityCheck==0 || now-self.lastCapacityCheck>=1.0){
        self.lastCapacityCheck=now;
        if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive && ![self eligibleNow]){
            self.failure=Failure(@"Источник или разрешение изменились.");[task cancel];return;
        }
        NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];NSNumber *capacity=nil;
        if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
           !AresTransferCapacityEnough(capacity.unsignedLongLongValue,(uint64_t)total,expected,AresAudioKindLimit(self.kind),2,32ULL*1024*1024)){
            self.failure=Failure(@"Недостаточно свободного места для загрузки и временной копии.");[task cancel];return;
        }
    }
    self.lastProgressTime=now;
    self.progress.message=expected>0?[NSString stringWithFormat:@"%d%%",(int)MIN(100.0,100.0*(double)total/(double)expected)]:[NSString stringWithFormat:@"%.1f МБ",(double)total/(1024.0*1024.0)];
}
- (void)mediaSession:(NSURLSession *)session task:(NSURLSessionTask *)task finishedFile:(NSURL *)location{
    if(self.finished || self.failure || task!=self.task)return;
    NSHTTPURLResponse *response=(NSHTTPURLResponse *)task.response;
    if(!AresAudioResponseForKind(response,self.sourceURL,self.kind) ||
       (UIApplication.sharedApplication.applicationState==UIApplicationStateActive && ![self eligibleNow])){
        self.failure=Failure(@"Источник, ответ или разрешение изменились.");return;
    }
    NSNumber *size=nil,*regular=nil,*link=nil;NSError *error=nil;
    if(![location getResourceValue:&size forKey:NSURLFileSizeKey error:&error] || !AresAudioReceivedLengthAllowed(self.kind,size.longLongValue,response.expectedContentLength) ||
       ![location getResourceValue:&regular forKey:NSURLIsRegularFileKey error:&error] || !regular.boolValue ||
       ![location getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:&error] || link.boolValue){
        self.failure=Failure(@"Получен повреждённый или слишком большой файл.");return;
    }
    NSNumber *capacity=nil;
    if([location getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
       !AresAudioCapacityEnough(capacity.unsignedLongLongValue,size.unsignedLongLongValue,1)){
        self.failure=Failure(@"Недостаточно свободного места для сохранения аудиофайла.");return;
    }
    NSURL *url=self.sourceURL;
    NSURL *dir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"AresVK-download-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
    NSFileManager *fm=NSFileManager.defaultManager;
    if(![fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:&error]){self.failure=Failure(@"Не удалось создать временную папку.");return;}
    self.temporaryDirectory=dir;
    NSURL *dst=[dir URLByAppendingPathComponent:[@"track" stringByAppendingPathExtension:url.pathExtension.lowercaseString]];
    if(![fm moveItemAtURL:location toURL:dst error:&error]){self.failure=Failure(@"Не удалось подготовить аудиофайл.");return;}
    self.downloaded=dst;
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    if(self.finished || task!=self.task)return;
    if(error && !self.downloaded && AresAudioMayRetry(error,self.attempts,UIApplication.sharedApplication.applicationState==UIApplicationStateActive && [self eligibleNow],self.failure!=nil)){
        [self.network invalidateAndCancel];self.network=nil;self.task=nil;
        self.progress.message=@"Соединение прервано. Повторная попытка…";
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{if(!self.finished)[self beginAttempt];});
        return;
    }
    if(error || self.failure || !self.downloaded){[self finishError:self.failure?:Failure(@"Не удалось получить аудиофайл. Проверьте подключение и доступность трека.")];return;}
    [self.network finishTasksAndInvalidate];self.network=nil;self.task=nil;
    [self endBackgroundAllowance];
    [self presentDownloaded];
}
- (void)presentDownloaded{
    if(self.finished || self.exporting || !self.downloaded)return;
    BOOL active=UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
    if(AresShouldDeferMediaExport(self.allowsBackground,active)){
        if(!self.foregroundObserver){
            __weak AresDirectAudioSession *weak=self;
            self.waitingForForeground=YES;
            self.foregroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
                AresDirectAudioSession *session=weak;if(!session)return;
                [session clearForegroundWait];[session presentDownloaded];
            }];
        }
        return;
    }
    if(!active){[self finishError:Failure(@"Вернитесь в приложение для сохранения файла.")];return;}
    [self clearForegroundWait];
    if(![self eligibleNow]){[self finishError:Failure(@"Источник или разрешение изменились.")];return;}
    [self afterProgress:^{
        if(self.finished || self.exporting)return;
        if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){[self presentDownloaded];return;}
        UIViewController *p=self.presenter;
        if(![self eligibleNow] || p.presentedViewController){
            [self finishError:Failure(@"Экран изменился. Повторите сохранение.")];return;
        }
        self.exporting=YES;
        __weak AresDirectAudioSession *weak=self;
        AresPresentAuthorizedAudioExport(p,self.downloaded,self.trackName,self.kind,^BOOL{
            AresDirectAudioSession *session=weak;
            return session && [session eligibleNow];
        },^(BOOL saved,NSError *exportError){
            if(self.finished)return;self.finished=YES;[self clean];[self showError:exportError];
        });
    }];
}
@end
BOOL AresStartAuthorizedAudioDownload(UIViewController *presenter,NSURL *url,NSString *trackName,AresAudioKind kind,BOOL (^stillEligible)(void)){
    if(!NSThread.isMainThread || !AresVerifiedHost() || !stillEligible || !AresAudioKindLimit(kind))return NO;
    NSURL *validated=AresDirectAudioURL(url);
    if(!validated || !presenter.viewIfLoaded.window ||
       presenter.presentedViewController || presenter.isBeingDismissed || presenter.transitionCoordinator || objc_getAssociatedObject(presenter,&SessionKey) ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
    if(!activeDownloads)activeDownloads=[NSHashTable weakObjectsHashTable];
    // One explicit transfer at a time; no parallel staging copies or competing pickers.
    if(activeDownloads.count || !stillEligible())return NO;
    AresMediaOperationLease *lease=[AresMediaOperationLease acquire];if(!lease)return NO;
    AresDirectAudioSession *s=[AresDirectAudioSession new];s.lease=lease;s.presenter=presenter;s.trackName=trackName;s.kind=kind;s.eligible=stillEligible;
    objc_setAssociatedObject(presenter,&SessionKey,s,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[activeDownloads addObject:s];[s start:validated];return YES;
}
void AresCancelDirectAudioDownloads(void){
    if(!NSThread.isMainThread)return;
    for(AresDirectAudioSession *s in activeDownloads.allObjects)[s cancel];
}
void AresCancelDirectAudioKind(AresAudioKind kind){
    if(!NSThread.isMainThread || !AresAudioKindLimit(kind))return;
    for(AresDirectAudioSession *session in activeDownloads.allObjects)
        if(session.kind==kind)[session cancel];
}

AresStatus AresBackgroundSupportStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    return AresVerifiedHost()?ARES_READY:ARES_HOST_CHANGED;
}
BOOL AresBackgroundSupportEnabled(void){return backgroundEnabled && AresBackgroundSupportStatus()==ARES_READY;}
AresState AresRequestBackgroundSupport(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    AresStatus s=AresBackgroundSupportStatus();
    backgroundEnabled=on && s==ARES_READY;
    if(!backgroundEnabled)for(AresDirectAudioSession *session in activeDownloads.allObjects)[session stopBackgroundSupport];
    return AresRequest(s,backgroundEnabled);
}
