#import "AresHost.h"
#import "AresRuntime.h"
#import "AresCache.h"
static BOOL running,launchHandled;
AresStatus AresHostCacheStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    return AresVerifiedHost()?ARES_READY:ARES_HOST_CHANGED;
}
BOOL AresAutoCacheEnabled(void){
    return AresHostCacheStatus()==ARES_READY && AresAutoCachePreference(NSUserDefaults.standardUserDefaults);
}
AresState AresRequestAutoCache(BOOL enabled){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    AresStatus status=AresHostCacheStatus();
    if(!enabled || status==ARES_READY)AresSetAutoCachePreference(NSUserDefaults.standardUserDefaults,enabled);
    return AresRequest(status,enabled);
}
BOOL AresClearHostResponseCache(void (^completion)(NSString *)){
    if(AresHostCacheStatus()!=ARES_READY || running)return NO;
    NSURLCache *cache=NSURLCache.sharedURLCache;
    if(!cache)return NO;
    running=YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        AresCacheResult result=AresClearResponseCache(cache);
        dispatch_async(dispatch_get_main_queue(),^{
            running=NO;
            if(completion){
                NSByteCountFormatter *format=[NSByteCountFormatter new];
                format.countStyle=NSByteCountFormatterCountStyleFile;
                NSString *message=[NSString stringWithFormat:
                    @"Сетевой кеш очищен.\nПамять: %@ → %@\nДиск: %@ → %@\nЗагрузки, черновики, настройки и кеш отдельных подсистем ВК не затронуты.",
                    [format stringFromByteCount:(long long)result.memoryBefore],[format stringFromByteCount:(long long)result.memoryAfter],
                    [format stringFromByteCount:(long long)result.diskBefore],[format stringFromByteCount:(long long)result.diskAfter]];
                completion(message);
            }
        });
    });
    return YES;
}
void AresRunAutoCacheAtLaunch(void){
    if(!NSThread.isMainThread || launchHandled)return;
    launchHandled=YES;
    if(AresAutoCacheEnabled())AresClearHostResponseCache(nil);
}
