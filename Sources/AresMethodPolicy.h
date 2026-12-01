#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "AresCore.h"
NS_ASSUME_NONNULL_BEGIN
// Host-independent, read-only method discovery. Testable with local fixture classes.
AresStatus AresFindOwnMethod(Class _Nullable cls, SEL _Nullable sel, const char * _Nullable encoding,
                            Class _Nullable requiredBase, Method _Nullable * _Nullable out);
NS_ASSUME_NONNULL_END
