#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Only the explicitly supplied Foundation response cache is affected.
typedef struct {
    NSUInteger memoryBefore,diskBefore,memoryAfter,diskAfter;
} AresCacheResult;
AresCacheResult AresClearResponseCache(NSURLCache *cache);
BOOL AresAutoCachePreference(NSUserDefaults *defaults);
void AresSetAutoCachePreference(NSUserDefaults *defaults,BOOL enabled);
NS_ASSUME_NONNULL_END
