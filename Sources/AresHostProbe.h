#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "AresCore.h"
NS_ASSUME_NONNULL_BEGIN
// Never mutates an inherited method. A known class hierarchy and exact encoding are mandatory.
AresStatus AresOwnMethod(NSString *className,NSString *selector,NSString *encoding,Class requiredBase,Method _Nullable * _Nullable out);
BOOL AresInstallIMP(Method method,IMP original,IMP replacement);
UIViewController * _Nullable AresVisiblePresenter(void);
NS_ASSUME_NONNULL_END
