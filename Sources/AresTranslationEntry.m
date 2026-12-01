#import "AresTranslationBridge.h"
// The Swift class is internal to the dylib. Do not expose its metadata symbol
// as part of the ABI used by separately linked test or host executables.
@interface AresTranslationBridge:NSObject
+ (nullable UIViewController *)controllerForText:(NSString *)text;
+ (nullable UIViewController *)languageSettingsController;
+ (nullable NSString *)preferredLanguage;
+ (NSString *)preferredLanguageTitle;
+ (void)resetLanguage;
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

BOOL AresTranslationLanguageAvailable(void){
    if(!AresTranslationAvailable())return NO;
    if(@available(iOS 18.0,*))return [AresTranslationBridge respondsToSelector:@selector(languageSettingsController)];
    return NO;
}
UIViewController *AresMakeLanguageSettingsController(void){
    return AresTranslationLanguageAvailable()?[AresTranslationBridge languageSettingsController]:nil;
}
NSString *AresPreferredTranslationLanguage(void){
    return NSThread.isMainThread?[AresTranslationBridge preferredLanguage]:nil;
}
NSString *AresPreferredTranslationLanguageTitle(void){
    return NSThread.isMainThread?[AresTranslationBridge preferredLanguageTitle]:@"Автоматически";
}
void AresResetTranslationLanguage(void){
    if(NSThread.isMainThread)[AresTranslationBridge resetLanguage];
}
