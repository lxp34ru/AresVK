#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Test-only screen suite, linked into org.aresvk.fixture, never the dylib.
NSDictionary *RunExtendedTestHost(UIViewController *parent,NSString *launchID);
// Separate interactive launch, driven by XCUITest; normal regression launch unchanged.
UIViewController *AresMakeInteractiveTestHost(void);
void AresInteractiveHostBackground(UIViewController *host);
void AresInteractiveHostActive(UIViewController *host);
NS_ASSUME_NONNULL_END
