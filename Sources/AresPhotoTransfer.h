#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Explicit transfer of an already authorized native original photo URL.
// Does not alter access restrictions or follow redirects.
BOOL AresStartPhotoTransfer(UIViewController *presenter,NSURL *url,BOOL (^stillEligible)(void),void (^completion)(NSString *message));
BOOL AresStartPhotoBatchTransfer(UIViewController *presenter,NSArray<NSURL *> *urls,BOOL (^stillEligible)(void),void (^completion)(NSString *message));
void AresCancelIneligiblePhotoTransfer(void);
NS_ASSUME_NONNULL_END
