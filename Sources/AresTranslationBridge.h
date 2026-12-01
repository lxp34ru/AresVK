#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Implemented in Swift, using only the public Apple system translation UI.
@interface AresTranslationBridge:NSObject
+ (nullable UIViewController *)controllerForText:(NSString *)text;
@end
NS_ASSUME_NONNULL_END
