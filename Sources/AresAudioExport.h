#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Call only after an explicit user action and a verified host-authorized file result.
// Completion: YES for a completed system copy; NO/nil for cancellation, NO/error for failure.
typedef void (^AresAudioExportCompletion)(BOOL saved,NSError * _Nullable error);
void AresPresentAuthorizedAudioExport(UIViewController *presenter,NSURL *fileURL,NSString * _Nullable trackName,BOOL (^stillEligible)(void),AresAudioExportCompletion completion);
NS_ASSUME_NONNULL_END
