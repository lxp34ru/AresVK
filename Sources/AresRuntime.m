#import "AresRuntime.h"
#import <objc/runtime.h>
#include <string.h>
BOOL AresVerifiedHost(void) {
    NSDictionary *i=NSBundle.mainBundle.infoDictionary;
    return [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.hvosty.app"] &&
      [i[@"CFBundleShortVersionString"] isEqual:@"1.0.4"] && [i[@"CFBundleVersion"] isEqual:@"29"];
}
AresStatus AresCheckMethod(NSString *className, NSString *selectorName,
                           NSString *expectedEncoding, BOOL classMethod) {
    if (!AresVerifiedHost()) return ARES_HOST_CHANGED;
    if (!className.length || !selectorName.length || !expectedEncoding.length) return ARES_INIT_FAILED;
    Class c=objc_lookUpClass(className.UTF8String);
    if (!c) return ARES_CLASS_MISSING;
    SEL s=NSSelectorFromString(selectorName);
    Method m=classMethod?class_getClassMethod(c,s):class_getInstanceMethod(c,s);
    if (!m) return ARES_METHOD_MISSING;
    const char *encoding=method_getTypeEncoding(m);
    if (!encoding || strcmp(encoding,expectedEncoding.UTF8String)) return ARES_ABI_CHANGED;
    return ARES_READY;
}
