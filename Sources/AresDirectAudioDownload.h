#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Explicit, native menu action only; the presenter must remain visible.
void AresStartDirectAudioDownload(UIViewController *presenter,NSURL *url,NSString * _Nullable trackName);
void AresCancelDirectAudioDownloads(void);
NS_ASSUME_NONNULL_END
