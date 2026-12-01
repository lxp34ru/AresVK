#import <UIKit/UIKit.h>
#import "AresCore.h"
NS_ASSUME_NONNULL_BEGIN
AresStatus AresInstallSettingsEntry(void (^openPanel)(UIViewController *presenter));
AresStatus AresSettingsEntryStatus(void);
AresStatus AresCallStatus(void);
AresStatus AresCallStatusForVideo(BOOL video);
BOOL AresCallEnabled(BOOL video);
AresState AresRequestCall(BOOL video, BOOL enable);
AresStatus AresVisibilityStatus(NSString *feature);
BOOL AresVisibilityEnabled(NSString *feature);
AresState AresRequestVisibility(NSString *feature,BOOL enable);
AresStatus AresPlayerGestureStatus(void);
BOOL AresPlayerGestureEnabled(void);
AresState AresRequestPlayerGesture(BOOL enable);
AresStatus AresCallButtonStatus(BOOL video);
BOOL AresCallButtonEnabled(BOOL video);
AresState AresRequestCallButton(BOOL video, BOOL enable);
AresStatus AresStoryVisibilityStatus(NSString *key);
BOOL AresStoryVisibilityEnabled(NSString *key);
AresState AresRequestStoryVisibility(NSString *key,BOOL enable);
AresStatus AresMusicDownloadStatus(void);
BOOL AresMusicDownloadEnabled(void);
AresState AresRequestMusicDownload(BOOL enable);
AresStatus AresMusicButtonStatus(void);
BOOL AresMusicButtonEnabled(void);
AresState AresRequestMusicButton(BOOL enable);
AresStatus AresHostLinksStatus(NSString *key);
BOOL AresHostLinksEnabled(NSString *key);
AresState AresRequestHostLinks(NSString *key,BOOL enable);
AresStatus AresHostControlsStatus(NSString *key);
BOOL AresHostControlsEnabled(NSString *key);
AresState AresRequestHostControls(NSString *key,BOOL enable);
AresStatus AresScreenshotPrivacyStatus(void);
BOOL AresScreenshotPrivacyEnabled(void);
AresState AresRequestScreenshotPrivacy(BOOL enable);
void AresRestoreAutoClipboardCheck(void);
AresStatus AresBackgroundSupportStatus(void);
BOOL AresBackgroundSupportEnabled(void);
AresState AresRequestBackgroundSupport(BOOL enable);
AresStatus AresHostCacheStatus(void);
BOOL AresAutoCacheEnabled(void);
AresState AresRequestAutoCache(BOOL enable);
BOOL AresClearHostResponseCache(void (^ _Nullable completion)(NSString *message));
void AresRunAutoCacheAtLaunch(void);
void AresResetHostFeatures(void);
NS_ASSUME_NONNULL_END
