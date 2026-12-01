#import "AresPhotoTransfer.h"
#import "AresPhotoFilePolicy.h"
#import "AresProfilePolicy.h"
#import "AresRuntime.h"
#import <Photos/Photos.h>
@interface AresPhotoTransfer:NSObject<NSURLSessionDownloadDelegate>
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,weak) UIAlertController *progress;
@property(nonatomic,strong) NSURL *source;
@property(nonatomic,strong) NSURL *directory,*file;
@property(nonatomic,copy) NSString *mime,*failure;
@property(nonatomic,strong) NSURLSession *session;
@property(nonatomic,strong) NSURLSessionDownloadTask *task;
@property(nonatomic,strong) id backgroundObserver;
@property(nonatomic,copy) BOOL (^eligible)(void);
@property(nonatomic,copy) void (^completion)(NSString *);
@property(nonatomic) BOOL finished,writing;
@property(nonatomic) NSTimeInterval lastProgress;
- (void)start;
- (void)finish:(NSString *)message;
@end
static AresPhotoTransfer *active;
@implementation AresPhotoTransfer
- (void)dealloc{
    if(_backgroundObserver)[NSNotificationCenter.defaultCenter removeObserver:_backgroundObserver];
    if(_directory)[NSFileManager.defaultManager removeItemAtURL:_directory error:nil];
}
- (void)finish:(NSString *)message{
    if(self.finished)return;self.finished=YES;
    [self.session invalidateAndCancel];self.session=nil;self.task=nil;
    if(self.backgroundObserver){[NSNotificationCenter.defaultCenter removeObserver:self.backgroundObserver];self.backgroundObserver=nil;}
    if(self.directory)[NSFileManager.defaultManager removeItemAtURL:self.directory error:nil];
    self.directory=nil;self.file=nil;self.source=nil;self.eligible=nil;
    void (^done)(NSString *)=self.completion;self.completion=nil;
    UIAlertController *a=self.progress;self.progress=nil;
    // Keep ownership through dismissal so a new session cannot race the old alert.
    void (^complete)(void)=^{if(active==self)active=nil;if(done)done(message);};
    if(a.presentingViewController && !a.isBeingDismissed)[a dismissViewControllerAnimated:UIApplication.sharedApplication.applicationState==UIApplicationStateActive completion:complete];
    else dispatch_async(dispatch_get_main_queue(),complete);
}
- (void)start{
    __weak AresPhotoTransfer *weak=self;
    self.backgroundObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){
        AresPhotoTransfer *s=weak;if(s && !s.writing)[s finish(@"Загрузка отменена при уходе в фон.")];
    }];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Скачать фото" message:@"Загрузка оригинального файла…" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action){
        AresPhotoTransfer *s=weak;if(s && !s.writing)[s finish(@"Загрузка отменена.")];
    }]];
    self.progress=a;
    NSURLSessionConfiguration *cfg=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    cfg.HTTPCookieStorage=nil;cfg.HTTPShouldSetCookies=NO;cfg.URLCredentialStorage=nil;cfg.URLCache=nil;
    cfg.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;cfg.timeoutIntervalForRequest=30;cfg.timeoutIntervalForResource=120;
    self.session=[NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:NSOperationQueue.mainQueue];
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:self.source];request.HTTPMethod=@"GET";request.HTTPShouldHandleCookies=NO;
    self.task=[self.session downloadTaskWithRequest:request];
    [self.presenter presentViewController:a animated:YES completion:^{
        if(self.finished)return;
        if(!self.eligible || !self.eligible() || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){[self finish(@"Фото изменилось. Повторите сохранение.")];return;}
        [self.task resume];
    }];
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
    if(self.finished || task!=self.task)return;
    if(total<0 || (uint64_t)total>AresPhotoFileLimit() || (expected>0 && (uint64_t)expected>AresPhotoFileLimit()) ||
       !AresPhotoResponseAllowed((NSHTTPURLResponse *)task.response,self.source)){
        self.failure=@"Источник не предоставил поддерживаемый оригинальный файл до 32 МБ.";[task cancel];return;
    }
    NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
    if(self.lastProgress && now-self.lastProgress<0.25 && !(expected>0 && total>=expected))return;
    self.lastProgress=now;
    self.progress.message=expected>0?[NSString stringWithFormat:@"Загрузка оригинала: %d%%",(int)MIN(100.0,100.0*total/(double)expected)]:[NSString stringWithFormat:@"Загружено %.1f МБ",total/(1024.0*1024.0)];
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didFinishDownloadingToURL:(NSURL *)location{
    if(self.finished || task!=self.task || self.failure)return;
    NSHTTPURLResponse *r=(NSHTTPURLResponse *)task.response;
    if(!AresPhotoResponseAllowed(r,self.source)){self.failure=@"Получен неподдерживаемый ответ сервера.";return;}
    NSNumber *size=nil,*regular=nil,*link=nil;
    if(![location getResourceValue:&size forKey:NSURLFileSizeKey error:nil] || !size.unsignedLongLongValue || size.unsignedLongLongValue>AresPhotoFileLimit() ||
       ![location getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
       ![location getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue){
        self.failure=@"Получен недопустимый временный файл.";return;
    }
    NSString *ext=AresPhotoFileExtension(r.MIMEType);if(!ext){self.failure=@"Формат фотографии не поддерживается.";return;}
    NSURL *directory=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"AresVK-photo-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
    NSFileManager *fm=NSFileManager.defaultManager;
    if(![fm createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:nil error:nil]){self.failure=@"Не удалось создать временную папку.";return;}
    self.directory=directory;
    NSURL *file=[directory URLByAppendingPathComponent:[@"photo" stringByAppendingPathExtension:ext]];
    if(![fm moveItemAtURL:location toURL:file error:nil]){self.failure=@"Не удалось подготовить фотографию.";return;}
    self.file=file;self.mime=r.MIMEType;
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    if(self.finished || task!=self.task)return;
    if(error || self.failure || !self.file){[self finish:self.failure?:@"Не удалось загрузить оригинал фотографии."];return;}
    [self.session finishTasksAndInvalidate];self.session=nil;self.task=nil;
    self.progress.message=@"Проверка формата фотографии…";
    NSURL *file=self.file;NSString *mime=self.mime;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        BOOL valid=AresPhotoFileValid(file,mime);
        dispatch_async(dispatch_get_main_queue(),^{
            if(self.finished)return;
            PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
            if(!valid){[self finish(@"Полученный файл повреждён или имеет неподдерживаемый формат.")];return;}
            if((status!=PHAuthorizationStatusAuthorized && status!=PHAuthorizationStatusLimited) ||
               UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || !self.eligible || !self.eligible()){
                [self finish(@"Фото или разрешение изменилось. Повторите сохранение.")];return;
            }
            self.writing=YES;self.progress.message=@"Сохранение оригинала в галерею…";
            [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
                [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:file];
            } completionHandler:^(BOOL success,NSError *error){
                dispatch_async(dispatch_get_main_queue(),^{[self finish:success?@"Оригинал фотографии сохранён.":@"Не удалось сохранить оригинал фотографии."];});
            }];
        });
    });
}
@end
BOOL AresStartPhotoTransfer(UIViewController *presenter,NSURL *url,BOOL (^eligible)(void),void (^completion)(NSString *)){
    if(!NSThread.isMainThread || active || !AresVerifiedHost() || !AresProfileImageURL(url) || !eligible || !eligible() || !completion ||
       !presenter.viewIfLoaded.window || presenter.presentedViewController || presenter.isBeingDismissed || presenter.transitionCoordinator ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
    NSNumber *capacity=nil;NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
    if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
       capacity.unsignedLongLongValue<2*AresPhotoFileLimit())return NO;
    AresPhotoTransfer *s=[AresPhotoTransfer new];s.presenter=presenter;s.source=url;s.eligible=eligible;s.completion=completion;
    active=s;[s start];return YES;
}
