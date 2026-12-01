#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "AresCore.h"
// Never mutates an inherited method. A known class hierarchy and exact encoding are mandatory.
AresStatus AresOwnMethod(NSString *className,NSString *selector,NSString *encoding,Class requiredBase,Method *out);
BOOL AresInstallIMP(Method method,IMP original,IMP replacement);
UIViewController * _Nullable AresVisiblePresenter(void);
