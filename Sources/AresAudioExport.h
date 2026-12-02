#import <UIKit/UIKit.h>
#import "AresDirectAudioPolicy.h"
@class AresAudioExportFile;
NS_ASSUME_NONNULL_BEGIN
// Construct only the system copy picker for an owned, staged local file.
// Does not present it or authorize a native export; production wrapper remains guarded.
UIDocumentPickerViewController * _Nullable AresMakeAudioExportPicker(AresAudioExportFile *staged);
// Call only after an explicit user action and a verified host-authorized file result.
// Completion: YES for a completed system copy; NO/nil for cancellation, NO/error for failure.
typedef void (^AresAudioExportCompletion)(BOOL saved,NSError * _Nullable error);
void AresPresentAuthorizedAudioExport(UIViewController *presenter,NSURL *fileURL,NSString * _Nullable trackName,AresAudioKind kind,BOOL (^stillEligible)(void),AresAudioExportCompletion completion);
// Cancels pending staging only, not a system copy already presented to the user.
void AresCancelPendingAudioExport(UIViewController * _Nullable presenter);
NS_ASSUME_NONNULL_END
