#import "AresCache.h"
#import <CoreFoundation/CoreFoundation.h>
static NSString *const AutoKey=@"AresVK.AutoClearCache.optin.v1";
AresCacheResult AresClearResponseCache(NSURLCache *cache){
    AresCacheResult result={cache.currentMemoryUsage,cache.currentDiskUsage,0,0};
    [cache removeAllCachedResponses];
    result.memoryAfter=cache.currentMemoryUsage;
    result.diskAfter=cache.currentDiskUsage;
    return result;
}
BOOL AresAutoCachePreference(NSUserDefaults *defaults){
    id value=[defaults objectForKey:AutoKey];
    return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID() && [value boolValue];
}
void AresSetAutoCachePreference(NSUserDefaults *defaults,BOOL enabled){
    if(enabled)[defaults setBool:YES forKey:AutoKey];
    else [defaults removeObjectForKey:AutoKey];
}
