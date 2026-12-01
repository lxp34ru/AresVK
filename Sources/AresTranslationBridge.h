#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Stable C/Objective-C boundary exported from the library.
BOOL AresTranslationAvailable(void);
UIViewController * _Nullable AresMakeTranslationController(NSString *text);
BOOL AresTranslationLanguageAvailable(void);
UIViewController * _Nullable AresMakeLanguageSettingsController(void);
NSString * _Nullable AresPreferredTranslationLanguage(void);
NSString *AresPreferredTranslationLanguageTitle(void);
void AresResetTranslationLanguage(void);
NS_ASSUME_NONNULL_END
