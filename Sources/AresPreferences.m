#import "AresPreferences.h"
#import <CoreFoundation/CoreFoundation.h>
#include "AresBoundedReadCore.h"
#define ARES_SETTINGS_MAX_BYTES 65536u
NSData *AresReadPreferencesFile(NSURL *url){
    if(![url isKindOfClass:NSURL.class] || !url.isFileURL)return nil;
    BOOL scoped=[url startAccessingSecurityScopedResource];
    NSMutableData *snapshot=[NSMutableData dataWithLength:ARES_SETTINGS_MAX_BYTES];
    size_t count=AresReadBoundedPath(url.fileSystemRepresentation,snapshot.mutableBytes,snapshot.length);
    if(scoped)[url stopAccessingSecurityScopedResource];
    if(!count)return nil;
    snapshot.length=count;
    return [snapshot copy];
}
static NSString *const PrefKey=@"AresVK.preferences.v1";
NSArray<NSString *> *AresPersistedVisualFeatureKeys(void){
    static NSArray *keys;static dispatch_once_t once;
    dispatch_once(&once,^{keys=@[@"HideChatBanner",@"NoDiscoverStories",@"PauseGesture",@"NoCallButton",@"NoVideoCallButton",@"FeedNoStoryBanner",@"NoCreateStory",@"DisableSwipeToCam",@"HidePeerBanner",@"DiscNoMain",@"DiscNoAudios",@"DiscNoClips",@"DiscNoGames",@"DiscNoGoods",@"DiscNoGroups",@"DiscNoMiniApps",@"DiscNoNews",@"DiscNoPeople",@"DiscNoVideos",@"RemoveDocs",@"RemoveFaves",@"RemoveQrScan",@"RemoveSupport",@"RemoveSecurity",@"RemoveVKPay",@"ProfilePic",@"ProfileInfo",@"ShowPlatform",@"FeedCopy",@"RedesignedTabs"];});
    return keys;
}
static NSDictionary *Defaults(void){return @{@"schema":@2,@"showUnavailable":@YES,@"visualFeatures":@[]};}
static BOOL IsBool(id v){return [v isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)v)==CFBooleanGetTypeID();}
static BOOL IsSchema(id v,NSInteger schema){
    return [v isKindOfClass:NSNumber.class] && !IsBool(v) && [v isEqualToNumber:@(schema)];
}
static NSSet<NSString *> *Allowed(void){
    static NSSet *set;static dispatch_once_t once;
    dispatch_once(&once,^{set=[NSSet setWithArray:AresPersistedVisualFeatureKeys()];});
    return set;
}
static NSArray<NSString *> *ValidateFeatures(id value){
    if(![value isKindOfClass:NSArray.class] || [value count]>Allowed().count)return nil;
    NSMutableSet *seen=[NSMutableSet set];
    for(id item in value){
        if(![item isKindOfClass:NSString.class] || ![Allowed() containsObject:item] || [seen containsObject:item])return nil;
        [seen addObject:item];
    }
    return [[seen allObjects] sortedArrayUsingSelector:@selector(compare:)];
}
static NSDictionary *Normalize(id value,NSArray *legacyFeatures){
    if(![value isKindOfClass:NSDictionary.class])return nil;
    NSDictionary *d=value;
    if(!IsBool(d[@"showUnavailable"]))return nil;
    if(IsSchema(d[@"schema"],1) && d.count==2)
        return @{@"schema":@2,@"showUnavailable":d[@"showUnavailable"],@"visualFeatures":legacyFeatures?:@[]};
    if(!IsSchema(d[@"schema"],2) || d.count!=3)return nil;
    NSArray *features=ValidateFeatures(d[@"visualFeatures"]);
    if(!features)return nil;
    return @{@"schema":@2,@"showUnavailable":d[@"showUnavailable"],@"visualFeatures":features};
}
static BOOL Fail(NSError **error){
    if(error)*error=[NSError errorWithDomain:@"AresVK.Preferences" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Неподдерживаемый файл настроек."}];
    return NO;
}
@implementation AresPreferences { NSUserDefaults *_defaults; }
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {self=[super init];if(self)_defaults=defaults;return self;}
- (NSDictionary *)snapshot {return Normalize([_defaults objectForKey:PrefKey],nil)?:Defaults();}
- (NSSet<NSString *> *)visualFeatures {return [NSSet setWithArray:self.snapshot[@"visualFeatures"]];}
- (void)setShowUnavailable:(BOOL)value {
    @synchronized(AresPreferences.class){
        NSMutableDictionary *d=[self.snapshot mutableCopy];d[@"showUnavailable"]=@(value);
        [_defaults setObject:d forKey:PrefKey];
    }
}
- (BOOL)setVisualFeature:(NSString *)key enabled:(BOOL)enabled{
    if(![Allowed() containsObject:key])return NO;
    // Panel and runtime preferences can wrap the same defaults in different instances.
    @synchronized(AresPreferences.class){
        NSMutableDictionary *d=[self.snapshot mutableCopy];
        NSMutableSet *features=[NSMutableSet setWithArray:d[@"visualFeatures"]];
        if(enabled)[features addObject:key];else [features removeObject:key];
        d[@"visualFeatures"]=[[features allObjects] sortedArrayUsingSelector:@selector(compare:)];
        [_defaults setObject:d forKey:PrefKey];
    }
    return YES;
}
- (BOOL)applyJSONData:(NSData *)data error:(NSError **)error {
    if(!data || !data.length || data.length>ARES_SETTINGS_MAX_BYTES)return Fail(error);
    id obj=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    @synchronized(AresPreferences.class){
        NSDictionary *normalized=Normalize(obj,self.snapshot[@"visualFeatures"]);
        if(!normalized)return Fail(error);
        [_defaults setObject:normalized forKey:PrefKey];
    }
    return YES;
}
- (NSData *)exportJSON:(NSError **)error {return [NSJSONSerialization dataWithJSONObject:self.snapshot options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:error];}
- (void)reset {
    @synchronized(AresPreferences.class){[_defaults removeObjectForKey:PrefKey];}
}
@end
