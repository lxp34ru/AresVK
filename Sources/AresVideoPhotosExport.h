#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Entry point for a future verified native context action. localURL must be a
// completed authorized source. stillEligible is rechecked on the main queue;
// it must verify the exact native context and explicit device-export right.
// Returns NO without starting or asking for permission if the host is unknown.
BOOL AresStartAuthorizedVideoPhotosExport(UIViewController *presenter,NSURL *localURL,
    BOOL (^stillEligible)(void),void (^completion)(BOOL saved,NSString * _Nullable error));
// Same guarded Photos transaction for an exact, explicitly authorized direct
// HTTPS MP4/MOV source. The eligibility callback must also verify URL identity.
BOOL AresStartAuthorizedVideoDownload(UIViewController *presenter,NSURL *source,
    BOOL (^stillEligible)(void),void (^completion)(BOOL saved,NSString * _Nullable error));
void AresCancelAuthorizedVideoPhotosExport(void);
NS_ASSUME_NONNULL_END
