#import "AresPhotoTransfer.h"
#import "AresPhotoFilePolicy.h"
#include "AresTransferBudget.h"
#import "AresMediaRetryPolicy.h"
#import "AresProfilePolicy.h"
#import "AresRuntime.h"
#import "AresMediaOperationLease.h"
#import <Photos/Photos.h>
@interface AresPhotoTransfer:NSObject<NSURLSessionDownloadDelegate>
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,strong) AresMediaOperationLease *lease;
@property(nonatomic,weak) UIAlertController *progress;
@property(nonatomic,strong) NSURL *source;
@property(nonatomic,copy) NSArray<NSURL *> *sources;
@property(nonatomic,strong) NSMutableArray<NSURL *> *validatedFiles;
@property(nonatomic) NSUInteger nextIndex;
@property(nonatomic) unsigned attemptsForCurrent;
@property(nonatomic) unsigned long long accumulatedBytes;
@property(nonatomic,strong) NSURL *directory,*file;
@property(nonatomic,copy) NSString *mime,*failure;
@property(nonatomic,strong) NSURLSession *session;
@property(nonatomic,strong) NSURLSessionDownloadTask *task;
@property(nonatomic,strong) id backgroundObserver;
@property(nonatomic,copy) BOOL (^eligible)(void);
@property(nonatomic,copy) void (^completion)(NSString *);
@property(nonatomic) BOOL finished,writing,validating,cancelledDuringValidation;
@property(nonatomic,copy) NSString *pendingFinishMessage;
@property(nonatomic) NSTimeInterval lastProgress,lastCapacityCheck;
- (void)start;
- (void)beginNext;
- (void)finish:(NSString *)message;
- (BOOL)eligibleNow;
@end
static AresPhotoTransfer *active;
@implementation AresPhotoTransfer
- (void)dealloc{
    if(_backgroundObserver)[NSNotificationCenter.defaultCenter removeObserver:_backgroundObserver];
    if(_directory)[NSFileManager.defaultManager removeItemAtURL:_directory error:nil];
}
- (void)finish:(NSString *)message{
    if(self.finished)return;
    if(self.validating){self.cancelledDuringValidation=YES;self.pendingFinishMessage=message;return;}
    self.finished=YES;
    [self.session invalidateAndCancel];self.session=nil;self.task=nil;
    if(self.backgroundObserver){[NSNotificationCenter.defaultCenter removeObserver:self.backgroundObserver];self.backgroundObserver=nil;}
    if(self.directory)[NSFileManager.defaultManager removeItemAtURL:self.directory error:nil];
    self.directory=nil;self.file=nil;self.source=nil;self.sources=nil;self.validatedFiles=nil;self.eligible=nil;
    void (^done)(NSString *)=self.completion;self.completion=nil;
    UIAlertController *a=self.progress;self.progress=nil;
    // Keep ownership through dismissal so a new session cannot race the old alert.
    void (^complete)(void)=^{[self.lease releaseReservation];self.lease=nil;if(active==self)active=nil;if(done)done(message);};
    if(a.presentingViewController && !a.isBeingDismissed)[a dismissViewControllerAnimated:UIApplication.sharedApplication.applicationState==UIApplicationStateActive completion:complete];
    else dispatch_async(dispatch_get_main_queue(),complete);
}
- (BOOL)eligibleNow{
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    UIViewController *p=self.presenter;
    return !self.finished && !self.cancelledDuringValidation && AresVerifiedHost() &&
        p.viewIfLoaded.window && !p.isBeingDismissed &&
        p.viewIfLoaded.window.windowScene.activationState==UISceneActivationStateForegroundActive &&
        UIApplication.sharedApplication.applicationState==UIApplicationStateActive &&
        (status==PHAuthorizationStatusAuthorized || status==PHAuthorizationStatusLimited) &&
        self.eligible && self.eligible();
}
- (void)start{
    __weak AresPhotoTransfer *weak=self;
    self.backgroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        AresPhotoTransfer *s=weak;if(s && !s.writing)[s finish:@"Загрузка отменена при уходе в фон."];
    }];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Скачать фото" message:@"Загрузка оригинального файла…" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action){
        AresPhotoTransfer *s=weak;if(s && !s.writing)[s finish:@"Загрузка отменена."];
    }]];
    self.progress=a;
    [self.presenter presentViewController:a animated:YES completion:^{[self beginNext];}];
}
- (void)beginNext{
    if(self.finished || self.task || self.validating || self.writing)return;
    if(self.nextIndex>=self.sources.count || self.attemptsForCurrent>=2 || ![self eligibleNow] ||
       !self.progress || self.presenter.presentedViewController!=self.progress){
        [self finish:@"Фото изменилось. Повторите сохранение."];return;
    }
    self.attemptsForCurrent++;
    self.source=self.sources[self.nextIndex];self.failure=nil;self.file=nil;self.mime=nil;self.lastProgress=0;self.lastCapacityCheck=0;
    self.progress.message=[NSString stringWithFormat:@"Загрузка фото %lu из %lu…",(unsigned long)self.nextIndex+1,(unsigned long)self.sources.count];
    NSURLSessionConfiguration *cfg=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    cfg.HTTPCookieStorage=nil;cfg.HTTPShouldSetCookies=NO;cfg.URLCredentialStorage=nil;cfg.URLCache=nil;
    cfg.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;cfg.timeoutIntervalForRequest=30;cfg.timeoutIntervalForResource=120;
    self.session=[NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:NSOperationQueue.mainQueue];
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:self.source];request.HTTPMethod=@"GET";request.HTTPShouldHandleCookies=NO;
    [request setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
    self.task=[self.session downloadTaskWithRequest:request];
    [self.task resume];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler{
    if(!self.finished && task==self.task)self.failure=@"Перенаправление оригинального файла не поддерживается.";
    completionHandler(nil);
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition,NSURLCredential *))completionHandler{
    if(!self.finished && task==self.task && [challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust])
        completionHandler(NSURLSessionAuthChallengePerformDefaultHandling,nil);
    else completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didWriteData:(int64_t)delta totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected{
    if(self.finished || self.failure || task!=self.task)return;
    if(self.accumulatedBytes>=AresPhotoBatchByteLimit()){
        self.failure=@"Превышен общий размер фотографий.";[task cancel];return;
    }
    uint64_t limit=MIN(AresPhotoFileLimit(),AresPhotoBatchByteLimit()-self.accumulatedBytes);
    if(total<0 || !AresTransferCapacityEnough(UINT64_MAX,(uint64_t)total,expected,limit,2,0) ||
       !AresPhotoResponseAllowed((NSHTTPURLResponse *)task.response,self.source)){
        self.failure=@"Источник не предоставил поддерживаемый оригинальный файл до 32 МБ.";[task cancel];return;
    }
    NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
    if(self.lastProgress && now-self.lastProgress<0.25 && !(expected>0 && total>=expected))return;
    self.lastProgress=now;
    // The completed originals remain staged until the single Photos transaction.
    // Free space already reflects those files and the current partial download.
    if(self.lastCapacityCheck==0 || now-self.lastCapacityCheck>=1.0){
        self.lastCapacityCheck=now;
        if(![self eligibleNow] || self.presenter.presentedViewController!=self.progress){
            self.failure=@"Фото или разрешение изменилось.";[task cancel];return;
        }
        NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];NSNumber *capacity=nil;
        uint64_t reserve=32ULL*1024*1024+self.accumulatedBytes;
        if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
           !AresTransferCapacityEnough(capacity.unsignedLongLongValue,(uint64_t)total,expected,limit,2,reserve)){
            self.failure=@"Недостаточно свободного места для загрузки фотографий.";[task cancel];return;
        }
    }
    NSString *detail=expected>0?[NSString stringWithFormat:@"%d%%",(int)MIN(100.0,100.0*total/(double)expected)]:[NSString stringWithFormat:@"%.1f МБ",total/(1024.0*1024.0)];
    self.progress.message=[NSString stringWithFormat:@"Фото %lu из %lu: %@",(unsigned long)self.nextIndex+1,(unsigned long)self.sources.count,detail];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didFinishDownloadingToURL:(NSURL *)location{
    if(self.finished || task!=self.task || self.failure)return;
    NSHTTPURLResponse *r=(NSHTTPURLResponse *)task.response;
    if(![self eligibleNow] || self.presenter.presentedViewController!=self.progress || !AresPhotoResponseAllowed(r,self.source)){self.failure=@"Получен неподдерживаемый ответ сервера или источник изменился.";return;}
    NSNumber *size=nil,*regular=nil,*link=nil;
    if(![location getResourceValue:&size forKey:NSURLFileSizeKey error:nil] || !AresPhotoBatchCanAppend(self.accumulatedBytes,size.unsignedLongLongValue) ||
       !AresPhotoReceivedLengthAllowed(size.longLongValue,r.expectedContentLength) ||
       ![location getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
       ![location getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue){
        self.failure=@"Получен недопустимый временный файл.";return;
    }
    NSString *ext=AresPhotoFileExtension(r.MIMEType);if(!ext){self.failure=@"Формат фотографии не поддерживается.";return;}
    NSFileManager *fm=NSFileManager.defaultManager;
    if(!self.directory){
        NSURL *directory=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"AresVK-photo-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
        if(![fm createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){self.failure=@"Не удалось создать временную папку.";return;}
        self.directory=directory;
    }
    NSURL *file=[self.directory URLByAppendingPathComponent:[[NSString stringWithFormat:@"photo-%lu",(unsigned long)self.nextIndex] stringByAppendingPathExtension:ext]];
    if(![fm moveItemAtURL:location toURL:file error:nil]){self.failure=@"Не удалось подготовить фотографию.";return;}
    self.file=file;self.mime=r.MIMEType;self.accumulatedBytes+=size.unsignedLongLongValue;
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    if(self.finished || task!=self.task)return;
    if(AresMediaMayRetry(error,self.attemptsForCurrent,[self eligibleNow],
                         self.failure!=nil,self.file!=nil)){
        [self.session invalidateAndCancel];self.session=nil;self.task=nil;
        self.progress.message=@"Соединение прервано. Повторная попытка…";
        NSUInteger index=self.nextIndex;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
            if(!self.finished && !self.task && self.nextIndex==index)[self beginNext];
        });
        return;
    }
    if(error || self.failure || !self.file){[self finish:self.failure?:@"Не удалось загрузить оригинал фотографии."];return;}
    [self.session finishTasksAndInvalidate];self.session=nil;self.task=nil;
    self.progress.message=@"Проверка формата фотографии…";self.validating=YES;
    NSURL *file=self.file;NSString *mime=self.mime;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        BOOL valid=AresPhotoFileValid(file,mime);
        dispatch_async(dispatch_get_main_queue(),^{
            self.validating=NO;
            if(self.finished)return;
            if(self.cancelledDuringValidation){[self finish:self.pendingFinishMessage];return;}
            if(!valid){[self finish:@"Полученный файл повреждён или имеет неподдерживаемый формат."];return;}
            if(![self eligibleNow] || self.presenter.presentedViewController!=self.progress){
                [self finish:@"Фото или разрешение изменилось. Повторите сохранение."];return;
            }
            [self.validatedFiles addObject:file];self.nextIndex++;self.attemptsForCurrent=0;
            if(self.nextIndex<self.sources.count){[self beginNext];return;}
            NSArray<NSURL *> *files=[self.validatedFiles copy];
            if(files.count!=self.sources.count){[self finish:@"Не удалось подготовить все фотографии."];return;}
            // Photos may copy all staged originals into the library. Recheck the
            // complete batch budget immediately before the single transaction.
            NSNumber *capacity=nil;
            NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
            if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
               !AresTransferCapacityEnough(capacity.unsignedLongLongValue,self.accumulatedBytes,-1,AresPhotoBatchByteLimit(),2,32ULL*1024*1024)){
                [self finish:@"Недостаточно свободного места для сохранения фотографий."];return;
            }
            self.writing=YES;self.progress.message=@"Сохранение в галерею…";
            for(UIAlertAction *action in self.progress.actions)action.enabled=NO;
            __block NSUInteger requested=0;
            [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
                for(NSURL *item in files){
                    PHAssetCreationRequest *request=[PHAssetCreationRequest creationRequestForAsset];
                    if(!request)continue;
                    PHAssetResourceCreationOptions *options=[PHAssetResourceCreationOptions new];
                    options.shouldMoveFile=NO;
                    [request addResourceWithType:PHAssetResourceTypePhoto fileURL:item options:options];
                    requested++;
                }
            } completionHandler:^(BOOL success,NSError *error){
                dispatch_async(dispatch_get_main_queue(),^{
                    NSString *message=success && requested==files.count?[NSString stringWithFormat:@"Сохранено оригиналов: %lu.",(unsigned long)files.count]:@"Не удалось сохранить фотографии.";
                    [self finish:message];
                });
            }];
        });
    });
}
@end
BOOL AresStartPhotoTransfer(UIViewController *presenter,NSURL *url,BOOL (^eligible)(void),void (^completion)(NSString *)){
    if(!url)return NO;
    return AresStartPhotoBatchTransfer(presenter,@[url],eligible,completion);
}
BOOL AresStartPhotoBatchTransfer(UIViewController *presenter,NSArray<NSURL *> *urls,BOOL (^eligible)(void),void (^completion)(NSString *)){
    if(!NSThread.isMainThread || active || !AresVerifiedHost() || !AresPhotoBatchURLsAllowed(urls) || !eligible || !eligible() || !completion ||
       !presenter.viewIfLoaded.window || presenter.presentedViewController || presenter.isBeingDismissed || presenter.transitionCoordinator ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
    NSNumber *capacity=nil;NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
    if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
       capacity.unsignedLongLongValue<32ULL*1024*1024)return NO;
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(status!=PHAuthorizationStatusAuthorized && status!=PHAuthorizationStatusLimited)return NO;
    AresMediaOperationLease *lease=[AresMediaOperationLease acquire];if(!lease)return NO;
    AresPhotoTransfer *s=[AresPhotoTransfer new];s.lease=lease;s.presenter=presenter;s.sources=[urls copy];s.validatedFiles=[NSMutableArray array];s.eligible=eligible;s.completion=completion;
    active=s;[s start];return YES;
}
void AresCancelIneligiblePhotoTransfer(void){
    if(NSThread.isMainThread && active && !active.writing && (!active.eligible || !active.eligible()))[active finish:@"Загрузка отменена."];
}
