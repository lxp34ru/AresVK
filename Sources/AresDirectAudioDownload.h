#import <UIKit/UIKit.h>
#import "AresDirectAudioPolicy.h"
NS_ASSUME_NONNULL_BEGIN
// Explicit native menu action only. stillEligible must verify the exact
// current native model, source URL and export permission for this audio kind.
// Called only on the main queue, never as a way to obtain additional rights.
BOOL AresStartAuthorizedAudioDownload(UIViewController *presenter,NSURL *url,NSString * _Nullable trackName,
    AresAudioKind kind,BOOL (^stillEligible)(void));
void AresCancelDirectAudioDownloads(void);
void AresCancelDirectAudioKind(AresAudioKind kind);
NS_ASSUME_NONNULL_END
