#import "AresVideoPhotosExport.h"
#import "AresVideoExportFile.h"
#import "AresVideoFilePolicy.h"
#import "AresTransferBudget.h"
#import "AresRuntime.h"
#import <Photos/Photos.h>

static BOOL PhotosAllowed(void){
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    return status==PHAuthorizationStatusAuthorized || status==PHAuthorizationStatusLimited;
}
static BOOL PresenterReady(UIViewController *p){
    return p.viewIfLoaded.window && !p.isBeingDismissed && !p.transitionCoordinator &&
           UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
}
@interface AresVideoPhotosSession:NSObject
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,weak) UIAlertController *alert;
@property(nonatomic,weak) UIAlertAction *cancelAction;
@property(nonatomic,strong) NSURL *source;
@property(nonatomic,strong) NSProgress *progress;
@property(nonatomic,strong) AresVideoExportFile *staged;
@property(nonatomic,strong) id backgroundObserver;
@property(nonatomic,copy) BOOL (^eligible)(void);
@property(nonatomic,copy) void (^completion)(BOOL,NSString *);
@property(nonatomic) BOOL preparing,writing,finished;
- (void)start;
- (void)cancel;
- (void)finish:(BOOL)saved message:(NSString *)message;
@end
static AresVideoPhotosSession *activeVideo;
@implementation AresVideoPhotosSession
- (void)finish:(BOOL)saved message:(NSString *)message{
    if(self.finished)return;self.finished=YES;
    if(self.backgroundObserver){[NSNotificationCenter.defaultCenter removeObserver:self.backgroundObserver];self.backgroundObserver=nil;}
    [self.staged discard];self.staged=nil;self.source=nil;self.eligible=nil;
    void (^done)(BOOL,NSString *)=self.completion;self.completion=nil;
    UIAlertController *alert=self.alert;self.alert=nil;
    void (^complete)(void)=^{if(activeVideo==self)activeVideo=nil;if(done)done(saved,message);};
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
    }];
}
@end
BOOL AresStartAuthorizedVideoPhotosExport(UIViewController *presenter,NSURL *localURL,BOOL (^stillEligible)(void),void (^completion)(BOOL,NSString *)){
    // Reject the wrong bundle before asking permission or evaluating private context.
    if(!NSThread.isMainThread || !AresVerifiedHost() || activeVideo || !completion || !stillEligible ||
       !localURL.isFileURL || !PresenterReady(presenter) || presenter.presentedViewController)return NO;
    id reason=NSBundle.mainBundle.infoDictionary[@"NSPhotoLibraryAddUsageDescription"];
    if(![reason isKindOfClass:NSString.class] || ![reason length] || !stillEligible())return NO;
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(!PhotosAllowed() && status!=PHAuthorizationStatusNotDetermined)return NO;
    AresVideoPhotosSession *s=[AresVideoPhotosSession new];
    s.presenter=presenter;s.source=localURL;s.eligible=stillEligible;s.completion=completion;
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
void AresCancelAuthorizedVideoPhotosExport(void){if(NSThread.isMainThread)[activeVideo cancel];}
