#import "AresDocumentPicker.h"
#import <objc/runtime.h>

static char pickerBindingKey;

@interface AresDocumentPickerBinding : NSObject <UIDocumentPickerDelegate, UIAdaptivePresentationControllerDelegate>
@property(nonatomic,weak) UIDocumentPickerViewController *picker;
@property(nonatomic,copy) void (^completion)(AresDocumentPickerResult, NSArray<NSURL *> *);
- (void)finish:(AresDocumentPickerResult)result urls:(NSArray<NSURL *> *)urls;
@end

@implementation AresDocumentPickerBinding
- (void)finish:(AresDocumentPickerResult)result urls:(NSArray<NSURL *> *)urls {
    void (^completion)(AresDocumentPickerResult, NSArray<NSURL *> *)=self.completion;
    if(!completion)return;
    self.completion=nil;
    UIDocumentPickerViewController *picker=self.picker;
    self.picker=nil;
    if(picker.delegate==self)picker.delegate=nil;
    if(picker.presentationController.delegate==self)picker.presentationController.delegate=nil;
    if(picker && objc_getAssociatedObject(picker,&pickerBindingKey)==self)
        objc_setAssociatedObject(picker,&pickerBindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    completion(result,urls);
}
- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if(picker==self.picker)[self finish:AresDocumentPicked urls:urls?:@[]];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)picker {
    if(picker==self.picker)[self finish:AresDocumentCancelled urls:@[]];
}
- (void)presentationControllerDidDismiss:(UIPresentationController *)controller {
    UIViewController *dismissed=controller.presentedViewController;
    if(!dismissed || dismissed!=self.picker)return;
    // Files can return its selection after the sheet has disappeared.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
        if(dismissed==self.picker)[self finish:AresDocumentDismissed urls:@[]];
    });
}
@end

void AresPresentDocumentPicker(UIViewController *presenter, UIDocumentPickerViewController *picker,
                               void (^completion)(AresDocumentPickerResult, NSArray<NSURL *> *)) {
    NSCParameterAssert(NSThread.isMainThread && completion);
    UIWindow *window=presenter.viewIfLoaded.window;
    if(!window.isKeyWindow || window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
       presenter.presentedViewController || presenter.isBeingDismissed || presenter.isMovingFromParentViewController ||
       presenter.navigationController.isBeingDismissed || presenter.transitionCoordinator ||
       (presenter.navigationController && presenter.navigationController.topViewController!=presenter) ||
       !picker || picker.presentingViewController || picker.delegate || objc_getAssociatedObject(picker,&pickerBindingKey)){
        completion(AresDocumentUnavailable,@[]);
        return;
    }

    AresDocumentPickerBinding *binding=[AresDocumentPickerBinding new];
    binding.picker=picker;
    binding.completion=completion;
    picker.delegate=binding;
    picker.presentationController.delegate=binding;
    objc_setAssociatedObject(picker,&pickerBindingKey,binding,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [presenter presentViewController:picker animated:YES completion:^{
        if(binding.picker==picker)picker.presentationController.delegate=binding;
    }];
    if(!picker.presentingViewController){
        // UIKit may forward the presentation to a containing controller.
        dispatch_async(dispatch_get_main_queue(),^{
            if(binding.picker==picker && !picker.presentingViewController && !picker.viewIfLoaded.window)
                [binding finish:AresDocumentUnavailable urls:@[]];
        });
    }
}
