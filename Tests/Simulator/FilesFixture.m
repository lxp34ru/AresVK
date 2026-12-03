#import <UIKit/UIKit.h>
#import "AresAudioExport.h"
#import "AresAudioExportFile.h"
#import "AresDocumentPicker.h"
#import "AresRuntime.h"
#import "FixturePhase.h"
#include <assert.h>

NSData *AresFixtureWave(void);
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
        [presenter presentViewController:picker animated:NO completion:^{
            presented=picker.presentingViewController!=nil;
            assert(presented);
            AresFixturePhase(@"files.dismiss");
            [picker dismissViewControllerAnimated:NO completion:^{
                dismissed=picker.presentingViewController==nil;
                dispatch_semaphore_signal(done);
            }];
        }];
    });
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC))==0);
    assert(presented && dismissed);
    assert([[NSData dataWithContentsOfURL:source] isEqual:original]);
    assert([[NSData dataWithContentsOfURL:staged.fileURL] isEqual:original]);
    NSURL *ownedURL=staged.fileURL;[staged discard];
    assert(![fm fileExistsAtPath:ownedURL.path]);
    dispatch_sync(dispatch_get_main_queue(),^{assert(!AresMakeAudioExportPicker(staged));});
    assert([fm removeItemAtURL:root error:nil]);
    // No user-selected destination, successful Files copy, or delegate cancellation.
    return @{@"presented":@YES,@"programmatically_dismissed":@YES,@"user_save_tested":@NO,@"unattached_rejected":@YES,
             @"source_preserved":@YES,@"cleanup":@YES,@"discarded_rejected":@YES};
}
