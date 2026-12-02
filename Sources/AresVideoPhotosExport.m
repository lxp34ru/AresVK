#import "AresVideoPhotosExport.h"
#import "AresVideoExportFile.h"
#import "AresVideoFilePolicy.h"
#import "AresTransferBudget.h"
#import "AresRuntime.h"
#import "AresMediaOperationLease.h"
#import "AresMediaRetryPolicy.h"
#import <Photos/Photos.h>

static BOOL PhotosAllowed(void){
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    return status==PHAuthorizationStatusAuthorized || status==PHAuthorizationStatusLimited;
}
static BOOL PresenterReady(UIViewController *p){
    return p.viewIfLoaded.window && !p.isBeingDismissed && !p.transitionCoordinator &&
           UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
}
@interface AresVideoPhotosSession:NSObject<NSURLSessionDownloadDelegate>
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,strong) AresMediaOperationLease *lease;
@property(nonatomic,weak) UIAlertController *alert;
@property(nonatomic,weak) UIAlertAction *cancelAction;
@property(nonatomic,strong) NSURL *source;
@property(nonatomic,strong) NSURL *remoteSource,*downloadDirectory,*downloaded;
@property(nonatomic,strong) NSURLSession *network;
@property(nonatomic,strong) NSURLSessionDownloadTask *task;
@property(nonatomic,copy) NSString *networkFailure;
@property(nonatomic) unsigned attempts;
@property(nonatomic) double lastUpdate,lastCapacity;
@property(nonatomic,strong) NSProgress *progress;
@property(nonatomic,strong) AresVideoExportFile *staged;
@property(nonatomic,strong) id backgroundObserver;
@property(nonatomic,copy) BOOL (^eligible)(void);
@property(nonatomic,copy) void (^completion)(BOOL,NSString *);
@property(nonatomic) BOOL preparing,writing,finished;
- (void)start;
- (void)beginDownload;
- (void)stage;
- (void)cancel;
- (void)finish:(BOOL)saved message:(NSString *)message;
@end
static AresVideoPhotosSession *activeVideo;
@implementation AresVideoPhotosSession
- (void)finish:(BOOL)saved message:(NSString *)message{
    if(self.finished)return;self.finished=YES;
    if(self.backgroundObserver){[NSNotificationCenter.defaultCenter removeObserver:self.backgroundObserver];self.backgroundObserver=nil;}
    [self.network invalidateAndCancel];self.network=nil;self.task=nil;
    [self.staged discard];self.staged=nil;self.source=nil;self.remoteSource=nil;self.eligible=nil;
    if(self.downloadDirectory)[NSFileManager.defaultManager removeItemAtURL:self.downloadDirectory error:nil];
    self.downloadDirectory=nil;self.downloaded=nil;
    void (^done)(BOOL,NSString *)=self.completion;self.completion=nil;
    UIAlertController *alert=self.alert;self.alert=nil;
    void (^complete)(void)=^{[self.lease releaseReservation];self.lease=nil;if(activeVideo==self)activeVideo=nil;if(done)done(saved,message);};
    if(alert.presentingViewController && !alert.isBeingDismissed)
        [alert dismissViewControllerAnimated:UIApplication.sharedApplication.applicationState==UIApplicationStateActive completion:complete];
    else dispatch_async(dispatch_get_main_queue(),complete);
}
- (void)cancel{
    if(self.finished || self.writing)return; // Photos transaction is not reversible here.
    [self.progress cancel];
    self.alert.message=@"Отмена…";
    if(!self.preparing)[self finish:NO message:nil];
    // During staging, ownership lasts until the worker has stopped and cleaned up.
}
- (BOOL)eligibleNow{
    return !self.finished && !self.progress.cancelled && AresVerifiedHost() &&
           PresenterReady(self.presenter) && self.eligible && self.eligible() && PhotosAllowed();
}
- (void)start{
    if(![self eligibleNow] || self.presenter.presentedViewController){[self finish:NO message:@"Экран или разрешение изменились."];return;}
    __weak AresVideoPhotosSession *weak=self;
    self.backgroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        [weak cancel];
    }];
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Сохранить видео" message:@"Подготовка видеофайла…" preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *cancel=[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action){[weak cancel];}];
    [alert addAction:cancel];self.alert=alert;self.cancelAction=cancel;
    [self.presenter presentViewController:alert animated:YES completion:^{
        if(![self eligibleNow] || self.presenter.presentedViewController!=alert){[self finish:NO message:nil];return;}
        if(self.remoteSource)[self beginDownload];else [self stage];
    }];
}
- (void)beginDownload{
    if(self.finished || self.task || self.preparing || self.writing)return;
    if(![self eligibleNow] || self.presenter.presentedViewController!=self.alert || self.attempts>=2){
        [self finish:NO message:@"Источник или разрешение изменились."];return;
    }
    self.attempts++;self.networkFailure=nil;self.lastUpdate=0;self.lastCapacity=0;
    self.alert.message=@"Загрузка видео…";
    NSURLSessionConfiguration *cfg=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    cfg.HTTPCookieStorage=nil;cfg.HTTPShouldSetCookies=NO;cfg.URLCredentialStorage=nil;cfg.URLCache=nil;
    cfg.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;
    cfg.timeoutIntervalForRequest=30;cfg.timeoutIntervalForResource=600;
    self.network=[NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:NSOperationQueue.mainQueue];
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:self.remoteSource];
    request.HTTPMethod=@"GET";request.HTTPShouldHandleCookies=NO;
    [request setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
    self.task=[self.network downloadTaskWithRequest:request];[self.task resume];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request completionHandler:(void (^)(NSURLRequest *))completionHandler{
    if(!self.finished && task==self.task)self.networkFailure=@"Перенаправление видео не поддерживается.";
    completionHandler(nil);
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition,NSURLCredential *))completionHandler{
    if(!self.finished && task==self.task && [challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust])
        completionHandler(NSURLSessionAuthChallengePerformDefaultHandling,nil);
    else completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didWriteData:(int64_t)delta totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected{
    if(self.finished || task!=self.task || self.networkFailure)return;
    if(total<0 || !AresVideoResponseAllowed((NSHTTPURLResponse *)task.response,self.remoteSource) ||
       !AresTransferCapacityEnough(UINT64_MAX,(uint64_t)total,expected,AresVideoFileLimit(),2,0)){
        self.networkFailure=@"Получен неподдерживаемый или слишком большой видеофайл.";[task cancel];return;
    }
    double now=NSProcessInfo.processInfo.systemUptime;
    if(!self.lastCapacity || now-self.lastCapacity>=1.0){
        self.lastCapacity=now;
        if(![self eligibleNow] || self.presenter.presentedViewController!=self.alert){
            self.networkFailure=@"Источник или разрешение изменились.";[task cancel];return;
        }
        NSNumber *capacity=nil;NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
        if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
           !AresTransferCapacityEnough(capacity.unsignedLongLongValue,(uint64_t)total,expected,AresVideoFileLimit(),2,32ULL*1024*1024)){
            self.networkFailure=@"Недостаточно свободного места для видео.";[task cancel];return;
        }
    }
    if(self.lastUpdate && now-self.lastUpdate<0.25 && !(expected>0 && total>=expected))return;
    self.lastUpdate=now;
    self.alert.message=expected>0?[NSString stringWithFormat:@"Загрузка: %d%%",(int)MIN(100.0,100.0*total/(double)expected)]:[NSString stringWithFormat:@"Загрузка: %.1f МБ",total/(1024.0*1024.0)];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didFinishDownloadingToURL:(NSURL *)location{
    if(self.finished || task!=self.task || self.networkFailure)return;
    NSHTTPURLResponse *response=(NSHTTPURLResponse *)task.response;
    NSNumber *size=nil,*regular=nil,*link=nil;
    if(![self eligibleNow] || !AresVideoResponseAllowed(response,self.remoteSource) ||
       ![location getResourceValue:&size forKey:NSURLFileSizeKey error:nil] ||
       !AresVideoReceivedLengthAllowed(size.longLongValue,response.expectedContentLength) ||
       ![location getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
       ![location getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue){
        self.networkFailure=@"Видео недоступно или загружено не полностью.";return;
    }
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
    NSURL *dir=[root URLByAppendingPathComponent:[@"AresVK-video-download-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
    if(![fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){
        self.networkFailure=@"Не удалось создать временную папку.";return;
    }
    self.downloadDirectory=dir;
    NSURL *file=[dir URLByAppendingPathComponent:[@"video" stringByAppendingPathExtension:self.remoteSource.pathExtension.lowercaseString]];
    if(![fm moveItemAtURL:location toURL:file error:nil]){self.networkFailure=@"Не удалось подготовить видео.";return;}
    self.downloaded=file;
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    if(self.finished || task!=self.task)return;
    if(AresMediaMayRetry(error,self.attempts,[self eligibleNow],self.networkFailure!=nil,self.downloaded!=nil)){
        [self.network invalidateAndCancel];self.network=nil;self.task=nil;
        self.alert.message=@"Соединение прервано. Повторная попытка…";
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{if(!self.finished)[self beginDownload];});
        return;
    }
    if(error || self.networkFailure || !self.downloaded){[self finish:NO message:self.networkFailure?:@"Не удалось загрузить видео."];return;}
    [self.network finishTasksAndInvalidate];self.network=nil;self.task=nil;
    self.source=self.downloaded;[self stage];
}
- (void)stage{
    if(![self eligibleNow] || self.presenter.presentedViewController!=self.alert){[self finish:NO message:@"Экран или разрешение изменились."];return;}
    UIAlertController *alert=self.alert;
    self.alert.message=@"Подготовка видеофайла…";
    self.preparing=YES;
    __block double last=0;
        NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
        [AresVideoExportFile stageVideoAtURL:self.source temporaryRoot:root progress:self.progress didCopy:^(uint64_t copied,uint64_t total){
            double now=NSProcessInfo.processInfo.systemUptime;
            if(last && now-last<0.25 && copied!=total)return;last=now;
            dispatch_async(dispatch_get_main_queue(),^{
                if(self.finished || self.progress.cancelled || self.writing)return;
                self.alert.message=copied==total?@"Проверка видео…":[NSString stringWithFormat:@"Подготовка: %d%%",(int)(100.0*copied/(double)total)];
            });
        } completion:^(AresVideoExportFile *file){
            dispatch_async(dispatch_get_main_queue(),^{
                self.preparing=NO;self.staged=file;
                // The worker has stopped reading the network-owned original.
                // Release it before the Photos transaction needs another copy.
                if(self.downloadDirectory){
                    [NSFileManager.defaultManager removeItemAtURL:self.downloadDirectory error:nil];
                    self.downloadDirectory=nil;self.downloaded=nil;self.source=nil;
                }
                if(self.progress.cancelled){[self finish:NO message:nil];return;}
                if(!file){[self finish:NO message:@"Не удалось подготовить видеофайл."];return;}
                if(![self eligibleNow] || self.presenter.presentedViewController!=alert){
                    [self finish:NO message:@"Экран или разрешение изменились."];return;
                }
                NSNumber *size=nil,*capacity=nil;NSURL *url=file.fileURL;
                if(![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] ||
                   !size.unsignedLongLongValue || size.unsignedLongLongValue>AresVideoFileLimit()){
                    [self finish:NO message:@"Видео недоступно."];return;
                }
                if([url getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
                   !AresTransferCapacityEnough(capacity.unsignedLongLongValue,0,size.longLongValue,AresVideoFileLimit(),1,32ULL*1024*1024)){
                    [self finish:NO message:@"Недостаточно места для сохранения видео."];return;
                }
                self.writing=YES;self.cancelAction.enabled=NO;self.alert.message=@"Сохранение в Фото…";
                __block BOOL created=NO;
                [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
                    PHAssetCreationRequest *request=[PHAssetCreationRequest creationRequestForAsset];
                    if(!request)return;
                    PHAssetResourceCreationOptions *options=[PHAssetResourceCreationOptions new];
                    options.shouldMoveFile=NO;
                    [request addResourceWithType:PHAssetResourceTypeVideo fileURL:url options:options];
                    created=YES;
                } completionHandler:^(BOOL success,NSError *error){
                    dispatch_async(dispatch_get_main_queue(),^{[self finish:success && created message:success && created?nil:@"Не удалось сохранить видео в Фото."];});
                }];
            });
        }];
}
@end
static BOOL StartVideo(UIViewController *presenter,NSURL *source,BOOL remote,BOOL (^stillEligible)(void),void (^completion)(BOOL,NSString *)){
    // Reject the wrong bundle before asking permission or evaluating private context.
    if(!NSThread.isMainThread || !AresVerifiedHost() || activeVideo || !completion || !stillEligible ||
       ![source isKindOfClass:NSURL.class] || !PresenterReady(presenter) || presenter.presentedViewController)return NO;
    NSURL *validated=remote?AresDirectVideoURL(source):(source.isFileURL?source:nil);
    if(!validated)return NO;
    id reason=NSBundle.mainBundle.infoDictionary[@"NSPhotoLibraryAddUsageDescription"];
    if(![reason isKindOfClass:NSString.class] || ![reason length] || !stillEligible())return NO;
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(!PhotosAllowed() && status!=PHAuthorizationStatusNotDetermined)return NO;
    AresMediaOperationLease *lease=[AresMediaOperationLease acquire];if(!lease)return NO;
    AresVideoPhotosSession *s=[AresVideoPhotosSession new];s.lease=lease;
    s.presenter=presenter;
    if(remote)s.remoteSource=validated;else s.source=validated;
    s.eligible=stillEligible;s.completion=completion;
    s.progress=[NSProgress progressWithTotalUnitCount:1];activeVideo=s;
    if(status==PHAuthorizationStatusNotDetermined){
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus result){
            dispatch_async(dispatch_get_main_queue(),^{
                if(s.finished)return;
                if(!PhotosAllowed()){[s finish:NO message:@"Нет разрешения на сохранение видео."];return;}
                [s start];
            });
        }];
    }else [s start];
    return YES;
}
BOOL AresStartAuthorizedVideoPhotosExport(UIViewController *presenter,NSURL *localURL,BOOL (^stillEligible)(void),void (^completion)(BOOL,NSString *)){
    return StartVideo(presenter,localURL,NO,stillEligible,completion);
}
BOOL AresStartAuthorizedVideoDownload(UIViewController *presenter,NSURL *source,BOOL (^stillEligible)(void),void (^completion)(BOOL,NSString *)){
    return StartVideo(presenter,source,YES,stillEligible,completion);
}
void AresCancelAuthorizedVideoPhotosExport(void){if(NSThread.isMainThread)[activeVideo cancel];}
