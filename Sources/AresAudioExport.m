#import "AresAudioExport.h"
#import "AresAudioExportFile.h"
#import "AresRuntime.h"
#import <objc/runtime.h>
static char SessionKey,PickerSessionKey;
static NSError *ExportError(NSString *message){return [NSError errorWithDomain:@"AresVK.AudioExport" code:5 userInfo:@{NSLocalizedDescriptionKey:message}];}
UIDocumentPickerViewController *AresMakeAudioExportPicker(AresAudioExportFile *staged){
    if(!NSThread.isMainThread || ![staged isKindOfClass:AresAudioExportFile.class])return nil;
    NSURL *url=staged.fileURL;NSNumber *regular=nil,*link=nil,*size=nil;
    if(!url.isFileURL || ![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] ||
       !regular.boolValue || ![url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue ||
       ![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] || !size.unsignedLongLongValue ||
       size.unsignedLongLongValue>AresDirectAudioLimit())return nil;
    return [[UIDocumentPickerViewController alloc] initForExportingURLs:@[url] asCopy:YES];
}
@interface AresAudioExportSession : NSObject <UIDocumentPickerDelegate,UIAdaptivePresentationControllerDelegate>
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,weak) UIDocumentPickerViewController *picker;
@property(nonatomic,strong) AresAudioExportFile *staged;
@property(nonatomic,copy) AresAudioExportCompletion completion;
@property(nonatomic,copy) BOOL (^eligible)(void);
@property(nonatomic) BOOL finished;
@property(nonatomic,strong) NSProgress *progress;
- (void)finish:(BOOL)saved error:(NSError *)error;
@end
@implementation AresAudioExportSession
- (void)finish:(BOOL)saved error:(NSError *)error{
    if(self.finished)return;self.finished=YES;
    [self.staged discard];self.staged=nil;
    AresAudioExportCompletion completion=self.completion;self.completion=nil;self.eligible=nil;
    UIDocumentPickerViewController *picker=self.picker;
    __attribute__((objc_precise_lifetime)) AresAudioExportSession *retained=self;
    if(picker && objc_getAssociatedObject(picker,&PickerSessionKey)==retained)objc_setAssociatedObject(picker,&PickerSessionKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    UIViewController *presenter=self.presenter;
    if(presenter && objc_getAssociatedObject(presenter,&SessionKey)==self)objc_setAssociatedObject(presenter,&SessionKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if(completion)completion(saved,error);
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller{
    if(controller==self.picker)[self finish:NO error:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls{
    if(controller==self.picker)[self finish:urls.count>0 error:urls.count?nil:ExportError(@"Не удалось сохранить аудиофайл.")];
}
- (void)presentationControllerDidDismiss:(UIPresentationController *)controller{
    UIViewController *picker=controller.presentedViewController;
    if(!picker || picker!=self.picker)return;
    // Dismissal may precede the document delegate. Give that callback a
    // bounded opportunity to complete before removing its staged source.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
        if(!self.finished && picker==self.picker)[self finish:NO error:nil];
    });
}
@end
void AresPresentAuthorizedAudioExport(UIViewController *presenter,NSURL *fileURL,NSString *trackName,AresAudioKind kind,BOOL (^stillEligible)(void),AresAudioExportCompletion completion){
    if(!completion)return;
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{AresPresentAuthorizedAudioExport(presenter,fileURL,trackName,kind,stillEligible,completion);});return;}
    if(!AresVerifiedHost() || !presenter.viewIfLoaded.window || presenter.presentedViewController || presenter.isBeingDismissed ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || objc_getAssociatedObject(presenter,&SessionKey) || !AresAudioKindLimit(kind) || !stillEligible || !stillEligible()){
        completion(NO,ExportError(@"Не удалось открыть выбор папки."));return;
    }
    AresAudioExportSession *session=[AresAudioExportSession new];session.presenter=presenter;session.completion=completion;session.eligible=stillEligible;
    session.progress=[NSProgress progressWithTotalUnitCount:1];
    objc_setAssociatedObject(presenter,&SessionKey,session,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSError *error=nil;
        NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
        AresAudioExportFile *staged=[AresAudioExportFile stageAudioAtURL:fileURL trackName:trackName temporaryRoot:root kind:kind progress:session.progress didCopy:nil error:&error];
        dispatch_async(dispatch_get_main_queue(),^{
            session.staged=staged;
            if(session.progress.cancelled){[session finish:NO error:nil];return;}
            UIViewController *p=session.presenter;
            if(!staged){[session finish:NO error:error?:ExportError(@"Не удалось подготовить аудиофайл.")];return;}
            if(!AresVerifiedHost() || !p.viewIfLoaded.window || p.presentedViewController || p.isBeingDismissed ||
               UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || p.viewIfLoaded.window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
               !session.eligible || !session.eligible()){
                [session finish:NO error:ExportError(@"Экран изменился. Повторите сохранение.")];return;
            }
            UIDocumentPickerViewController *picker=AresMakeAudioExportPicker(staged);
            if(!picker){[session finish:NO error:ExportError(@"Подготовленный файл недоступен.")];return;}
            picker.delegate=session;session.picker=picker;picker.presentationController.delegate=session;
            objc_setAssociatedObject(picker,&PickerSessionKey,session,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [p presentViewController:picker animated:YES completion:^{picker.presentationController.delegate=session;}];
        });
    });
}

void AresCancelPendingAudioExport(UIViewController *presenter){
    if(!NSThread.isMainThread || !presenter)return;
    AresAudioExportSession *session=objc_getAssociatedObject(presenter,&SessionKey);
    if(session && !session.finished && !session.picker)[session.progress cancel];
}
