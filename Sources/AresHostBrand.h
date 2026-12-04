#import <UIKit/UIKit.h>
#import "AresCore.h"

NS_ASSUME_NONNULL_BEGIN
AresStatus AresMainLayoutStatus(void);
AresStatus AresInstallMainLayout(void);
AresStatus AresHostBrandStatus(void);
void AresApplyHostBrand(UIViewController *main);
void AresRestoreHostBrand(void);
void AresResetHostBrand(void);
void AresPresentHostBrand(UIViewController *presenter);
NS_ASSUME_NONNULL_END
