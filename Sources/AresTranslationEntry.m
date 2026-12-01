#import "AresTranslationBridge.h"
// The Swift class is internal to the dylib. Do not expose its metadata symbol
// as part of the ABI used by separately linked test or host executables.
@interface AresTranslationBridge:NSObject
+ (nullable UIViewController *)controllerForText:(NSString *)text;
@end
BOOL AresTranslationAvailable(void){
    if(!NSThread.isMainThread)return NO;
    if(@available(iOS 17.4,*))return [AresTranslationBridge respondsToSelector:@selector(controllerForText:)];
    return NO;
}
UIViewController *AresMakeTranslationController(NSString *text){
    if(!AresTranslationAvailable() || ![text isKindOfClass:NSString.class])return nil;
    return [AresTranslationBridge controllerForText:text];
}
