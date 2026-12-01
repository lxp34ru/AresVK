#import <UIKit/UIKit.h>
#import "AresCore.h"
NS_ASSUME_NONNULL_BEGIN
// Experimental adapters for the exact inspected host build. No authentication or network hooks.
AresStatus AresInstallSettingsEntry(void (^openPanel)(UIViewController *presenter));
AresStatus AresSettingsEntryStatus(void);
AresStatus AresCallStatus(void);
BOOL AresCallEnabled(BOOL video);
AresState AresRequestCall(BOOL video, BOOL enable);
NS_ASSUME_NONNULL_END
