#import <Foundation/Foundation.h>
#import "AresCore.h"
// Read-only compatibility probe. Never changes the host or installs a hook.
AresStatus AresCheckMethod(NSString *className, NSString *selectorName,
                           NSString *expectedEncoding, BOOL classMethod);
BOOL AresVerifiedHost(void);
NSString *AresHostUUID(void);
BOOL AresVerifiedFrameworkImage(NSString *frameworkSuffix,NSString *expectedUUID);
BOOL AresVerifiedClassImage(Class cls,NSString *frameworkSuffix,NSString *expectedUUID);
