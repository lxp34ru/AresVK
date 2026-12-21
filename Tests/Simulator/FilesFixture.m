#import <UIKit/UIKit.h>
#import "AresAudioExport.h"
#import "AresAudioExportFile.h"
#import "AresDocumentPicker.h"
#import "AresRuntime.h"
#import "FixturePhase.h"
#include <assert.h>

NSData *AresFixtureWave(void);
@interface AresDeferredPickerPresenter : UIViewController
@property(nonatomic,copy) void (^documentPresented)(UIDocumentPickerViewController *);
@end
@implementation AresDeferredPickerPresenter
- (void)presentViewController:(UIViewController *)controller animated:(BOOL)animated completion:(void (^)(void))completion{
    if(![controller isKindOfClass:UIDocumentPickerViewController.class]){
        [super presentViewController:controller animated:animated completion:completion];return;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,200*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        [super presentViewController:controller animated:animated completion:^{
            if(completion)completion();
            void (^presented)(UIDocumentPickerViewController *)=self.documentPresented;
            self.documentPresented=nil;
            if(presented)presented((UIDocumentPickerViewController *)controller);
        }];
    });
}
@end

UIViewController *AresMakeRegressionRoot(void){return [AresDeferredPickerPresenter new];}

static void WaitForCompletedPickerToClose(UIDocumentPickerViewController *picker,unsigned attempts,void (^closed)(BOOL)){
    if(!picker.presentingViewController){closed(YES);return;}
    if(!attempts){closed(NO);return;}
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        WaitForCompletedPickerToClose(picker,attempts-1,closed);
    });
}

NSDictionary *RunFixtureFiles(UIViewController *presenter){
    assert(!NSThread.isMainThread && !AresVerifiedHost());
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]);
    NSData *original=AresFixtureWave();
    NSURL *source=[root URLByAppendingPathComponent:@"source.wav"];
    assert([original writeToURL:source atomically:YES]);
    AresAudioExportFile *staged=[AresAudioExportFile stageAudioAtURL:source trackName:@"AresVK fixture" temporaryRoot:root error:nil];
    assert(staged && [[NSData dataWithContentsOfURL:staged.fileURL] isEqual:original]);
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block BOOL presented=NO,dismissed=NO;
    __block NSUInteger callbacks=0;
    dispatch_async(dispatch_get_main_queue(),^{
        AresFixturePhase(@"files.present");
        assert(presenter.viewIfLoaded.window && !presenter.presentedViewController);
        UIDocumentPickerViewController *picker=AresMakeAudioExportPicker(staged);assert(picker);
        __block NSUInteger rejected=0;
        AresPresentDocumentPicker([UIViewController new],picker,^(AresDocumentPickerResult result,NSArray<NSURL *> *urls){
            assert(result==AresDocumentUnavailable && !urls.count);
            rejected++;
        });
        assert(rejected==1 && !picker.delegate && !picker.presentingViewController);
        assert([presenter isKindOfClass:AresDeferredPickerPresenter.class]);
        AresDeferredPickerPresenter *rootPresenter=(AresDeferredPickerPresenter *)presenter;
        rootPresenter.documentPresented=^(UIDocumentPickerViewController *visible){
            presented=visible==picker && picker.presentingViewController!=nil;
            assert(presented);
            assert([[NSData dataWithContentsOfURL:staged.fileURL] isEqual:original]);
            id<UIDocumentPickerDelegate> delegate=picker.delegate;
            assert([delegate respondsToSelector:@selector(documentPickerWasCancelled:)]);
            [delegate documentPickerWasCancelled:picker];
            [delegate documentPickerWasCancelled:picker];
            assert(callbacks==1);
            AresFixturePhase(@"files.dismiss");
            // The helper must close a completed picker even when the provider
            // delivers its final callback without dismissing its remote UI.
            // The fixture deliberately does not dismiss the controller itself.
            WaitForCompletedPickerToClose(picker,100,^(BOOL closed){
                dismissed=closed;
                assert(!picker.delegate && !presenter.presentedViewController);
                dispatch_semaphore_signal(done);
            });
        };
        AresPresentDocumentPicker(presenter,picker,^(AresDocumentPickerResult result,NSArray<NSURL *> *urls){
            assert(result==AresDocumentCancelled && !urls.count);
            callbacks++;
        });
    });
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC))==0);
    assert(presented && dismissed && callbacks==1);
    assert([[NSData dataWithContentsOfURL:source] isEqual:original]);
    assert([[NSData dataWithContentsOfURL:staged.fileURL] isEqual:original]);
    NSURL *ownedURL=staged.fileURL;[staged discard];
    assert(![fm fileExistsAtPath:ownedURL.path]);
    dispatch_sync(dispatch_get_main_queue(),^{assert(!AresMakeAudioExportPicker(staged));});
    assert([fm removeItemAtURL:root error:nil]);
    // This regression sends the cancellation delegate directly. XCUITest drives the real picker controls.
    return @{@"presented":@YES,@"programmatically_dismissed":@YES,@"completed_picker_closed_by_helper":@YES,@"user_save_tested":@NO,@"unattached_rejected":@YES,
             @"source_preserved":@YES,@"cleanup":@YES,@"discarded_rejected":@YES,@"deferred_presentation":@YES};
}
