#import "AresAudioExport.h"
#import "AresAudioExportFile.h"
#import "AresRuntime.h"
#import <objc/runtime.h>
static char SessionKey;
static NSError *ExportError(NSString *message){return [NSError errorWithDomain:@"AresVK.AudioExport" code:5 userInfo:@{NSLocalizedDescriptionKey:message}];}
@interface AresAudioExportSession : NSObject <UIDocumentPickerDelegate,UIAdaptivePresentationControllerDelegate>
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,weak) UIDocumentPickerViewController *picker;
@property(nonatomic,strong) AresAudioExportFile *staged;
@property(nonatomic,copy) AresAudioExportCompletion completion;
@property(nonatomic) BOOL finished;
- (void)finish:(BOOL)saved error:(NSError *)error;
@end
@implementation AresAudioExportSession
- (void)finish:(BOOL)saved error:(NSError *)error{
    if(self.finished)return;self.finished=YES;
    [self.staged discard];self.staged=nil;
    AresAudioExportCompletion completion=self.completion;self.completion=nil;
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
    if(controller.presentedViewController==self.picker)[self finish:NO error:nil];
}
@end
void AresPresentAuthorizedAudioExport(UIViewController *presenter,NSURL *fileURL,NSString *trackName,AresAudioExportCompletion completion){
    if(!completion)return;
    if(!NSThread.isMainThread){dispatch_async(dispatch_get_main_queue(),^{AresPresentAuthorizedAudioExport(presenter,fileURL,trackName,completion);});return;}
    if(!AresVerifiedHost() || !presenter.viewIfLoaded.window || presenter.presentedViewController || presenter.isBeingDismissed ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || objc_getAssociatedObject(presenter,&SessionKey)){
        completion(NO,ExportError(@"Не удалось открыть выбор папки."));return;
    }
    AresAudioExportSession *session=[AresAudioExportSession new];session.presenter=presenter;session.completion=completion;
    objc_setAssociatedObject(presenter,&SessionKey,session,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSError *error=nil;
        NSURL *root=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
        AresAudioExportFile *staged=[AresAudioExportFile stageAudioAtURL:fileURL trackName:trackName temporaryRoot:root error:&error];
        dispatch_async(dispatch_get_main_queue(),^{
            session.staged=staged;
            UIViewController *p=session.presenter;
            if(!staged){[session finish:NO error:error?:ExportError(@"Не удалось подготовить аудиофайл.")];return;}
            if(!p.viewIfLoaded.window || p.presentedViewController || p.isBeingDismissed ||
               UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
                [session finish:NO error:ExportError(@"Экран изменился. Повторите сохранение.")];return;
            }
            UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc] initForExportingURLs:@[staged.fileURL] asCopy:YES];
            picker.delegate=session;session.picker=picker;picker.presentationController.delegate=session;
            [p presentViewController:picker animated:YES completion:^{picker.presentationController.delegate=session;}];
        });
    });
}
