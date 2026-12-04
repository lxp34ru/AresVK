#import <Foundation/Foundation.h>
#import "AresPreferences.h"
#import "AresLinks.h"
#import "AresCategories.h"
#import "AresDirectAudioPolicy.h"
#import "AresMediaRetryPolicy.h"
#import "AresCache.h"
#import "AresVisibilityPolicy.h"
#import "AresProfilePolicy.h"
#import "AresTabPolicy.h"
#include <assert.h>
#include <limits.h>
void TestAudioExport(void);
void TestVideoPolicy(void);
static NSData *J(NSString *s){return [s dataUsingEncoding:NSUTF8StringEncoding];}
int main(void){@autoreleasepool{
    NSString *suite=[@"AresVK.Tests." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:suite];
    [ud setObject:@"host-value" forKey:@"host.test"];
    AresPreferences *p=[[AresPreferences alloc] initWithDefaults:ud];
    assert([p.snapshot[@"showUnavailable"] boolValue]);
    assert([p applyJSONData:J(@"{\"schema\":1,\"showUnavailable\":false}") error:nil]);
    assert(![p.snapshot[@"showUnavailable"] boolValue]);
    for(NSString *s in @[@"{}",@"[]",@"null",@"{\"schema\":2,\"showUnavailable\":true}",@"{\"schema\":true,\"showUnavailable\":false}",@"{\"schema\":1,\"showUnavailable\":1}",@"{\"schema\":1,\"showUnavailable\":true,\"token\":\"x\"}",@"not json"]){
        assert(![p applyJSONData:J(s) error:nil]);assert(![p.snapshot[@"showUnavailable"] boolValue]);
    }
    assert(![p applyJSONData:[NSMutableData dataWithLength:65537] error:nil]);
    NSData *round=[p exportJSON:nil];assert(round);
    [p reset];assert([p.snapshot[@"showUnavailable"] boolValue]);
    assert([p applyJSONData:round error:nil]);assert(![p.snapshot[@"showUnavailable"] boolValue]);
    [p reset];assert([[ud objectForKey:@"host.test"] isEqual:@"host-value"]);
    assert([p.snapshot[@"schema"] isEqual:@2] && p.visualFeatures.count==0);
    assert([p setVisualFeature:@"FeedCopy" enabled:YES]);
    assert([p setVisualFeature:@"DiscNoAudios" enabled:YES]);
    assert(![p setVisualFeature:@"NoSsDetection" enabled:YES]);
    assert(![p setVisualFeature:@"AutoCheckCb" enabled:YES]);
    assert(![p setVisualFeature:@"NoMusicRestricts" enabled:YES]);
    [p setShowUnavailable:NO];
    assert(([p.visualFeatures isEqual:[NSSet setWithArray:@[@"FeedCopy",@"DiscNoAudios"]]]));
    AresPreferences *reopened=[[AresPreferences alloc] initWithDefaults:ud];
    assert([reopened.visualFeatures isEqual:p.visualFeatures]);
    assert(![reopened.snapshot[@"showUnavailable"] boolValue]);
    assert([p applyJSONData:J(@"{\"schema\":1,\"showUnavailable\":true}") error:nil]);
    assert(p.visualFeatures.count==2);
    NSData *visualRound=[p exportJSON:nil];assert(visualRound);
    NSDictionary *before=p.snapshot;
    for(NSString *bad in @[
      @"{\"schema\":2,\"showUnavailable\":true,\"visualFeatures\":[\"NoSsDetection\"]}",
      @"{\"schema\":2,\"showUnavailable\":true,\"visualFeatures\":[\"FeedCopy\",\"FeedCopy\"]}",
      @"{\"schema\":2,\"showUnavailable\":true,\"visualFeatures\":[1]}",
      @"{\"schema\":2,\"showUnavailable\":true,\"visualFeatures\":{},\"token\":\"secret\"}",
      @"{\"schema\":2,\"showUnavailable\":true,\"visualFeatures\":[],\"token\":\"secret\"}"]){
        assert(![p applyJSONData:J(bad) error:nil]);assert([p.snapshot isEqual:before]);
    }
    assert([p setVisualFeature:@"FeedCopy" enabled:NO]);assert(![p.visualFeatures containsObject:@"FeedCopy"]);
    [p reset];assert(!p.visualFeatures.count);
    assert([p applyJSONData:visualRound error:nil]);assert(p.visualFeatures.count==2);
    [p reset];assert(!p.visualFeatures.count && [[ud objectForKey:@"host.test"] isEqual:@"host-value"]);
    NSURL *settingsRoot=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *fm=NSFileManager.defaultManager;
    assert([fm createDirectoryAtURL:settingsRoot withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]);
    NSURL *settings=[settingsRoot URLByAppendingPathComponent:@"settings.json"];
    assert([visualRound writeToURL:settings atomically:YES]);
    NSData *read=AresReadPreferencesFile(settings);assert([read isEqual:visualRound]);
    assert([p applyJSONData:read error:nil] && p.visualFeatures.count==2);
    NSDictionary *savedSnapshot=p.snapshot;
    assert(!AresReadPreferencesFile(settingsRoot));
    assert(!AresReadPreferencesFile([NSURL URLWithString:@"https://example.test/settings.json"]));
    assert(!AresReadPreferencesFile([settingsRoot URLByAppendingPathComponent:@"missing.json"]));
    NSURL *link=[settingsRoot URLByAppendingPathComponent:@"link.json"];
    assert([fm createSymbolicLinkAtURL:link withDestinationURL:settings error:nil]);
    assert(!AresReadPreferencesFile(link));
    assert([[NSData data] writeToURL:settings atomically:YES] && !AresReadPreferencesFile(settings));
    assert([[NSMutableData dataWithLength:65537] writeToURL:settings atomically:YES] && !AresReadPreferencesFile(settings));
    assert([[NSMutableData dataWithLength:65536] writeToURL:settings atomically:YES] && AresReadPreferencesFile(settings).length==65536);
    assert([p.snapshot isEqual:savedSnapshot]);
    assert([fm removeItemAtURL:settingsRoot error:nil]);[p reset];
    puts("PASS: schema 2 visual preferences, legacy compatibility, restart persistence, strict import allowlist and reset; bounded local file snapshot");
    NSArray<NSString *> *keys=AresPersistedVisualFeatureKeys();
    NSData *legacy=J(@"{\"schema\":1,\"showUnavailable\":false}");
    dispatch_queue_t concurrent=dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0);
    for(unsigned cycle=0;cycle<8;cycle++){
        [p reset];
        dispatch_apply(keys.count+1,concurrent,^(size_t index){
            if(index==keys.count)assert([reopened applyJSONData:legacy error:nil]);
            else assert([p setVisualFeature:keys[index] enabled:YES]);
        });
        assert([p.visualFeatures isEqual:[NSSet setWithArray:keys]]);
        assert(![reopened.snapshot[@"showUnavailable"] boolValue]);
    }
    [p reset];
    puts("PASS: concurrent visual updates and legacy import preserve a complete preference snapshot");
    for(NSString *s in @[@"https://vk.com/id1",@"https://m.vk.ru/wall1_2",@" https://VK.com/ "])assert(AresPublicVKURL(s));
    for(NSString *s in @[@"http://vk.com",@"javascript:alert(1)",@"https://vk.com.evil.example",@"https://vk.com@evil.example",@"https://user@vk.com",@"https://vk.com:444",@"https://vk.com\\@evil.example",@"file:///tmp/x",@""])assert(!AresPublicVKURL(s));
    assert(AresCategories().count==5);
    NSMutableSet *groups=[NSMutableSet set];
    for(NSString *c in AresCategories())for(NSString *g in AresSections(c)){assert(![groups containsObject:g]);[groups addObject:g];assert([AresCategoryForGroup(g) isEqual:c]);}
    assert(groups.count==10);assert(!AresCategoryForGroup(@"unknown"));
    puts("PASS: five categories, ten unique subgroups, no orphan group");
    assert(!AresAutoCachePreference(ud));AresSetAutoCachePreference(ud,YES);
    assert(AresAutoCachePreference(ud));AresSetAutoCachePreference(ud,NO);
    assert(!AresAutoCachePreference(ud));
    [ud setObject:@"YES" forKey:@"AresVK.AutoClearCache.optin.v1"];assert(!AresAutoCachePreference(ud));
    assert([[ud objectForKey:@"host.test"] isEqual:@"host-value"]);
    NSURLCache *cache=[[NSURLCache alloc] initWithMemoryCapacity:1024*1024 diskCapacity:0 directoryURL:nil];
    NSURLCache *other=[[NSURLCache alloc] initWithMemoryCapacity:1024*1024 diskCapacity:0 directoryURL:nil];
    NSURL *cacheURL=[NSURL URLWithString:@"https://cache.example.test/item"];
    NSURLRequest *request=[NSURLRequest requestWithURL:cacheURL];
    NSHTTPURLResponse *response=[[NSHTTPURLResponse alloc] initWithURL:cacheURL statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Cache-Control":@"max-age=3600",@"Content-Type":@"text/plain"}];
    NSCachedURLResponse *stored=[[NSCachedURLResponse alloc] initWithResponse:response data:J(@"test") userInfo:nil storagePolicy:NSURLCacheStorageAllowedInMemoryOnly];
    [cache storeCachedResponse:stored forRequest:request];[other storeCachedResponse:stored forRequest:request];
    assert([cache cachedResponseForRequest:request]);assert([other cachedResponseForRequest:request]);
    AresCacheResult result=AresClearResponseCache(cache);
    assert(![cache cachedResponseForRequest:request]);assert([other cachedResponseForRequest:request]);
    assert(result.memoryAfter<=result.memoryBefore);
    puts("PASS: explicit cache clearing, cache isolation and strict opt-in preference");
    [ud removePersistentDomainForName:suite];
    puts("PASS: preferences schema, rejection, roundtrip, reset isolation, URL validation");
    for(NSString *s in @[@"https://example.test/a",@"http://example.test/a?q=1",@"https://notvk.com/"])assert(AresExternalWebURL(s));
    for(NSString *s in @[@"https://vk.com/id1",@"https://m.vk.ru/x",@"https://vk.com./x",@"https://oauth.vk.com/x",@"https://vk.cc/x",@"https://user@example.test/x",@"https://example.test:444/x",@"file:///tmp/x",@"javascript:alert(1)",@"https://example.test\\@vk.com"])assert(!AresExternalWebURL(s));
    puts("PASS: external links exclude VK domains, credentials and non-web schemes");
    assert(AresVisibilityKeys(YES).count==10);assert(AresVisibilityKeys(NO).count==6);
    for(unsigned flags=0;flags<16;flags++)
        assert(AresMenuSelectionMatches(@"RemoveDocs",@[@"Файлы"],!!(flags&1),!!(flags&2),!!(flags&4),!!(flags&8))==(flags==15));
    assert(!AresMenuSelectionMatches(@"RemoveDocs",@[@"Поддержка"],YES,YES,YES,YES));
    assert(!AresMenuSelectionMatches(@"RemoveDocs",(@[@"Файлы",@"Поддержка"]),YES,YES,YES,YES));
    assert(!AresMenuSelectionMatches(@"DiscNoMain",@[@"All"],YES,YES,YES,YES));
    assert(!AresMenuSelectionMatches(nil,@[],YES,YES,YES,YES));
    assert([AresVisibilityKeyForTitle(@"Все",YES) isEqual:@"DiscNoMain"]);assert([AresVisibilityKeyForTitle(@"All",YES) isEqual:@"DiscNoMain"]);
    assert([AresVisibilityKeyForTitle(@"Музыка",YES) isEqual:@"DiscNoAudios"]);assert([AresVisibilityKeyForTitle(@"Music",YES) isEqual:@"DiscNoAudios"]);
    assert([AresVisibilityKeyForTitle(@"Клипы",YES) isEqual:@"DiscNoClips"]);assert([AresVisibilityKeyForTitle(@"Clips",YES) isEqual:@"DiscNoClips"]);
    assert([AresVisibilityKeyForTitle(@"Игры",YES) isEqual:@"DiscNoGames"]);assert([AresVisibilityKeyForTitle(@"Games",YES) isEqual:@"DiscNoGames"]);
    assert([AresVisibilityKeyForTitle(@"Товары",YES) isEqual:@"DiscNoGoods"]);assert([AresVisibilityKeyForTitle(@"Goods",YES) isEqual:@"DiscNoGoods"]);
    assert([AresVisibilityKeyForTitle(@"Сообщества",YES) isEqual:@"DiscNoGroups"]);assert([AresVisibilityKeyForTitle(@"Communities",YES) isEqual:@"DiscNoGroups"]);
    assert([AresVisibilityKeyForTitle(@"Сервисы",YES) isEqual:@"DiscNoMiniApps"]);assert([AresVisibilityKeyForTitle(@"Services",YES) isEqual:@"DiscNoMiniApps"]);
    assert([AresVisibilityKeyForTitle(@"Новости",YES) isEqual:@"DiscNoNews"]);assert([AresVisibilityKeyForTitle(@"News",YES) isEqual:@"DiscNoNews"]);
    assert([AresVisibilityKeyForTitle(@"Люди",YES) isEqual:@"DiscNoPeople"]);assert([AresVisibilityKeyForTitle(@"People",YES) isEqual:@"DiscNoPeople"]);
    assert([AresVisibilityKeyForTitle(@"Видео",YES) isEqual:@"DiscNoVideos"]);assert([AresVisibilityKeyForTitle(@"Videos",YES) isEqual:@"DiscNoVideos"]);
    assert([AresVisibilityKeyForTitle(@"Файлы",NO) isEqual:@"RemoveDocs"]);assert([AresVisibilityKeyForTitle(@"Files",NO) isEqual:@"RemoveDocs"]);
    assert([AresVisibilityKeyForTitle(@"Закладки",NO) isEqual:@"RemoveFaves"]);assert([AresVisibilityKeyForTitle(@"Bookmarks",NO) isEqual:@"RemoveFaves"]);
    assert([AresVisibilityKeyForTitle(@"Вход через QR-код",NO) isEqual:@"RemoveQrScan"]);assert([AresVisibilityKeyForTitle(@"Sign In With QR Code",NO) isEqual:@"RemoveQrScan"]);
    assert([AresVisibilityKeyForTitle(@"Поддержка",NO) isEqual:@"RemoveSupport"]);assert([AresVisibilityKeyForTitle(@"Support",NO) isEqual:@"RemoveSupport"]);
    assert([AresVisibilityKeyForTitle(@"VK ID",NO) isEqual:@"RemoveSecurity"]);assert([AresVisibilityKeyForTitle(@"VK ID",NO) isEqual:@"RemoveSecurity"]);
    assert([AresVisibilityKeyForTitle(@"VK Pay",NO) isEqual:@"RemoveVKPay"]);assert([AresVisibilityKeyForTitle(@"VK Pay",NO) isEqual:@"RemoveVKPay"]);
    assert(!AresVisibilityKeyForTitle(@"Музыка и видео",YES));
    assert(!AresVisibilityKeyForTitle(@"VK ID",YES));
    assert(!AresVisibilityKeyForTitle(@"Файлы",YES));
    assert(!AresVisibilityKeyForTitle(nil,NO));
    assert(!AresVisibilityMatchLabels(@[@"Музыка",@"Видео"],YES));
    assert(!AresVisibilityMatchLabels(@[@"Файлы",@"Поддержка"],NO));
    assert(([AresVisibilityMatchLabels(@[@"Music",@"Музыка",@"12"],YES) isEqual:@"DiscNoAudios"]));
    puts("PASS: exact localized search/menu mappings and ambiguous labels");
    assert(AresProfileImageURL(@"https://example.test/photo.jpg?size=original"));
    for(NSString *s in @[@"http://example.test/a.jpg",@"https://user@example.test/a.jpg",@"https://example.test:444/a.jpg",@"file:///a.jpg",@"https://example.test/a.jpg#fragment",@"https://example.test\\a.jpg"])assert(!AresProfileImageURL(s));
    assert([AresProfileIdentifier(@123) isEqual:@"123"]);assert([AresProfileIdentifier(@"123") isEqual:@"123"]);
    for(id v in @[@0,@(-1),@1.2,@"01",@"12a",@"",@"12345678901234567890"])assert(!AresProfileIdentifier(v));
    assert(!AresProfilePlatformText(NO,YES,YES));
    assert([AresProfilePlatformText(YES,YES,NO) isEqual:@"Мобильное устройство"]);
    assert([AresProfilePlatformText(YES,NO,YES) isEqual:@"VK Мессенджер"]);
    assert([AresProfilePlatformText(YES,NO,NO) isEqual:@"Точная платформа не указана"]);
    for(unsigned flags=0;flags<64;flags++)assert(AresProfilePhotoEligible(!!(flags&1),!!(flags&2),!!(flags&4),!!(flags&8),!!(flags&16),!!(flags&32))==(flags==1));
    puts("PASS: profile original URL, photo restriction policy, identifier and visible platform policy");
    extern void TestRuntimePolicy(void);TestRuntimePolicy();
    assert([AresTabIdentifier(@"feed.home") isEqual:@"feed.home"]);
    for(id value in @[@"",@42,@"feed home",@"feed/home",@"вкладка"])assert(!AresTabIdentifier(value));
    assert([AresBadgeText(@"") isEqual:@""]);assert([AresBadgeText(@" ") isEqual:@" "]);
    assert([AresBadgeText(@"99+") isEqual:@"99+"]);assert([AresBadgeText(@"⭐") isEqual:@"⭐"]);
    for(id value in @[@"  ",@"\n",@42,@"12345678901234567"])assert(!AresBadgeText(value));
    for(unsigned b=0;b<32;b++)assert(AresStartupMaySwitch(!!(b&1),!!(b&2),!!(b&4),!!(b&8),!!(b&16))==(b==31));
    NSArray *tabs=@[@"feed",@"messages",@"music",@"profile"];
    assert(([AresVisibleTabIDs(tabs,[NSSet setWithObject:@"music"],@"messages") isEqual:@[@"feed",@"messages",@"profile"]]));
    assert(!AresVisibleTabIDs(tabs,[NSSet setWithObject:@"messages"],@"messages"));
    assert(!AresVisibleTabIDs(tabs,[NSSet setWithObject:@"unknown"],@"messages"));
    assert(!AresVisibleTabIDs(@[@"feed",@"feed"],[NSSet set],@"feed"));
    assert(!AresVisibleTabIDs(tabs,[NSSet set],@"unknown"));
    assert(!AresVisibleTabIDs(@[@"a",@"b",@"c",@"d",@"e",@"f",@"g"],[NSSet set],@"a"));
    assert(([AresVisibleTabIDs(@[@"feed"],[NSSet set],@"feed") isEqual:@[@"feed"]]));
    NSArray *ordered=@[@"profile",@"music",@"messages",@"feed"];
    assert(([AresOrderedVisibleTabIDs(tabs,ordered,[NSSet setWithObject:@"music"],@"messages") isEqual:@[@"profile",@"messages",@"feed"]]));
    assert(([AresOrderedVisibleTabIDs(tabs,ordered,[NSSet set],@"messages") isEqual:ordered]));
    assert(!AresOrderedVisibleTabIDs(tabs,@[@"feed",@"feed",@"music",@"profile"],[NSSet set],@"feed"));
    assert(!AresOrderedVisibleTabIDs(tabs,@[@"feed",@"messages",@"music",@"unknown"],[NSSet set],@"feed"));
    assert(!AresOrderedVisibleTabIDs(tabs,@[@"feed",@"messages"],[NSSet set],@"feed"));
    assert(!AresOrderedVisibleTabIDs(tabs,ordered,[NSSet setWithObject:@"messages"],@"messages"));
    assert(!AresOrderedVisibleTabIDs(tabs,ordered,[NSSet setWithObject:@"unknown"],@"messages"));
    assert(!AresOrderedVisibleTabIDs(tabs,nil,[NSSet set],@"messages"));
    // The local layout stores only stable identifiers and is independent of host defaults.
    NSString *layoutSuite=[@"AresVK.TabLayout.Test." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *layoutDefaults=[[NSUserDefaults alloc] initWithSuiteName:layoutSuite];
    [layoutDefaults setObject:@"host-data" forKey:@"host.test"];
    assert(!AresReadTabLayout(layoutDefaults));
    NSSet *layoutHidden=[NSSet setWithObject:@"music"];
    assert(AresStoreTabLayout(layoutDefaults,tabs,ordered,layoutHidden,@"messages"));
    NSDictionary *saved=AresReadTabLayout(layoutDefaults);
    assert([saved[@"order"] isEqual:ordered]);
    assert(([saved[@"hidden"] isEqual:@[@"music"]]));
    assert(saved.count==3);
    NSUserDefaults *reopenedLayout=[[NSUserDefaults alloc] initWithSuiteName:layoutSuite];
    assert([AresReadTabLayout(reopenedLayout) isEqual:saved]);
    assert([AresTabLayoutForSource(saved,tabs,@"messages") isEqual:saved]);
    assert([AresTabLayoutForSource(saved,ordered,@"messages") isEqual:saved]);
    assert(!AresTabLayoutForSource(saved,tabs,@"music"));
    assert(!AresTabLayoutForSource(saved,@[@"feed",@"messages",@"music",@"new"],@"messages"));
    assert(!AresTabLayoutForSource(saved,@[@"feed",@"messages",@"music"],@"messages"));
    assert(!AresStoreTabLayout(layoutDefaults,tabs,ordered,layoutHidden,@"music"));
    assert([AresReadTabLayout(layoutDefaults) isEqual:saved]);
    for(id invalid in @[
      @{},@[],@{@"schema":@YES,@"order":ordered,@"hidden":@[]},
      @{@"schema":@2,@"order":ordered,@"hidden":@[]},
      @{@"schema":@1,@"order":ordered,@"hidden":@[],@"account":@"no"},
      @{@"schema":@1,@"order":@[@"feed",@"feed"],@"hidden":@[]},
      @{@"schema":@1,@"order":@[@"feed",@3],@"hidden":@[]},
      @{@"schema":@1,@"order":ordered,@"hidden":@[@"unknown"]},
      @{@"schema":@1,@"order":ordered,@"hidden":@[@"music",@"music"]},
      @{@"schema":@1,@"order":ordered,@"hidden":ordered}]){
        [layoutDefaults setObject:invalid forKey:@"AresVK.TabLayout.v1"];
        assert(!AresReadTabLayout(layoutDefaults));
    }
    assert(AresStoreTabLayout(layoutDefaults,tabs,ordered,layoutHidden,@"messages"));
    assert(AresStoreTabLayout(layoutDefaults,tabs,tabs,[NSSet set],@"messages"));
    assert(!AresReadTabLayout(layoutDefaults));
    assert(AresStoreTabLayout(layoutDefaults,tabs,ordered,layoutHidden,@"messages"));
    AresResetTabLayout(layoutDefaults);assert(!AresReadTabLayout(layoutDefaults));
    assert([[layoutDefaults objectForKey:@"host.test"] isEqual:@"host-data"]);
    [layoutDefaults removePersistentDomainForName:layoutSuite];
    puts("PASS: native tab identity, badge reset/hide text, startup, visible-tab selection and local layout persistence guards");
    extern void TestPhotoPolicy(void);
    extern void TestMediaOperationLease(void);
    TestPhotoPolicy();TestMediaOperationLease();
    TestAudioExport();TestVideoPolicy();
    for(NSString *s in @[@"https://example.test/a.mp3",@"https://example.test/a.M4A?x=1",@"https://example.test:443/music/a.flac"])assert(AresDirectAudioURL(s));
    for(NSString *s in @[@"http://example.test/a.mp3",@"https://example.test/a.m3u8",@"https://example.test/audio",@"https://user@example.test/a.mp3",@"https://example.test:444/a.mp3",@"https://example.test/a.mp3#fragment",@"file:///tmp/a.mp3",@"https://example.test/a.mp3\\x"])assert(!AresDirectAudioURL(s));
    NSURL *url=AresDirectAudioURL(@"https://example.test/a.mp3");
    NSHTTPURLResponse *good=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"audio/mpeg",@"Content-Length":@"1024"}];
    assert(AresDirectAudioResponse(good));
    for(unsigned k=0;k<4;k++)for(unsigned flags=0;flags<16;flags++)
        assert(AresAudioExportEligible((AresAudioKind)k,!!(flags&1),!!(flags&2),!!(flags&4),!!(flags&8))==(k<3 && flags==3));
    assert(AresAudioKindLimit(AresAudioKindMusic)==AresDirectAudioLimit());
    assert(AresAudioKindLimit(AresAudioKindClip)==AresDirectAudioLimit());
    assert(AresAudioKindLimit(AresAudioKindVoice)==64ULL*1024*1024);
    assert(AresAudioResponseForKind(good,url,AresAudioKindVoice));
    NSURL *voiceURL=[NSURL URLWithString:@"https://example.test/voice.ogg"];
    NSHTTPURLResponse *voiceResponse=[[NSHTTPURLResponse alloc] initWithURL:voiceURL statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"application/ogg",@"Content-Length":@"728"}];
    assert(AresAudioResponseForKind(voiceResponse,voiceURL,AresAudioKindVoice));
    assert(!AresAudioResponseForKind(voiceResponse,voiceURL,AresAudioKindMusic));
    assert(!AresAudioResponseForKind(voiceResponse,voiceURL,AresAudioKindClip));
    assert(!AresAudioResponseForKind(voiceResponse,url,AresAudioKindVoice));
    assert(!AresAudioResponseForKind(good,url,(AresAudioKind)3));
    for(unsigned k=0;k<3;k++){
        AresAudioKind kind=(AresAudioKind)k;
        int64_t max=(int64_t)AresAudioKindLimit(kind);
        assert(AresAudioReceivedLengthAllowed(kind,max,max));
        assert(AresAudioReceivedLengthAllowed(kind,max,-1));
        assert(!AresAudioReceivedLengthAllowed(kind,max+1,-1));
        assert(!AresAudioReceivedLengthAllowed(kind,0,-1));
        assert(!AresAudioReceivedLengthAllowed(kind,1,-2));
        assert(!AresAudioReceivedLengthAllowed(kind,1023,1024));
        assert(!AresAudioReceivedLengthAllowed(kind,1025,1024));
    }
    NSHTTPURLResponse *voiceTooLarge=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"audio/mpeg",@"Content-Length":@"67108865"}];
    assert(!AresAudioResponseForKind(voiceTooLarge,url,AresAudioKindVoice));
    assert(AresAudioResponseForKind(voiceTooLarge,url,AresAudioKindClip));
    for(NSDictionary *extra in @[@{@"Content-Encoding":@"gzip"},@{@"Content-Range":@"bytes 0-1023/2048"}]){
        NSMutableDictionary *headers=[@{@"Content-Type":@"audio/mpeg",@"Content-Length":@"1024"} mutableCopy];
        [headers addEntriesFromDictionary:extra];
        NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:headers];
        assert(!AresDirectAudioResponse(r));
    }
    assert(AresDirectAudioResponseForSource(good,url));
    assert(!AresDirectAudioResponseForSource(good,nil));
    assert(!AresDirectAudioResponseForSource(nil,url));
    assert(!AresDirectAudioResponseForSource(good,[NSURL URLWithString:@"https://example.test/other.mp3"]));
    assert(!AresDirectAudioResponseForSource(good,[NSURL URLWithString:@"https://example.test/a.mp3?other=1"]));
    const unsigned long long reserve=32ULL*1024*1024, size=1024*1024;
    assert(AresAudioCapacityEnough(reserve+2*size,size,2));
    assert(!AresAudioCapacityEnough(reserve+2*size-1,size,2));
    assert(AresAudioCapacityEnough(reserve+size,size,1));
    assert(!AresAudioCapacityEnough(0,size,1));
    assert(!AresAudioCapacityEnough(ULLONG_MAX,0,1));
    assert(!AresAudioCapacityEnough(ULLONG_MAX,AresDirectAudioLimit()+1,1));
    assert(!AresAudioCapacityEnough(ULLONG_MAX,size,3));
    NSError *transient=[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNetworkConnectionLost userInfo:nil];
    assert(AresAudioMayRetry(transient,1,YES,NO));
    for(NSNumber *code in @[@(NSURLErrorTimedOut),@(NSURLErrorNetworkConnectionLost),@(NSURLErrorNotConnectedToInternet),@(NSURLErrorCannotConnectToHost)]){
        NSError *retryError=[NSError errorWithDomain:NSURLErrorDomain code:code.integerValue userInfo:nil];
        for(unsigned attempts=0;attempts<4;attempts++)for(unsigned flags=0;flags<8;flags++)
            assert(AresMediaMayRetry(retryError,attempts,!!(flags&1),!!(flags&2),!!(flags&4))==(attempts==1 && flags==1));
    }
    assert(!AresMediaMayRetry(nil,1,YES,NO,NO));
    assert(!AresMediaMayRetry([NSError errorWithDomain:@"Other" code:NSURLErrorTimedOut userInfo:nil],1,YES,NO,NO));
    for(NSNumber *code in @[@(NSURLErrorCancelled),@(NSURLErrorUserAuthenticationRequired),@(NSURLErrorServerCertificateUntrusted),@(NSURLErrorBadServerResponse)])
        assert(!AresMediaMayRetry([NSError errorWithDomain:NSURLErrorDomain code:code.integerValue userInfo:nil],1,YES,NO,NO));
    puts("PASS: common retry policy accepts only first transient failure, active app, no rejected policy and no accepted file");
    assert(!AresAudioMayRetry(transient,2,YES,NO));
    assert(!AresAudioMayRetry(transient,1,NO,NO));
    assert(!AresAudioMayRetry(transient,1,YES,YES));
    for(NSNumber *code in @[@(NSURLErrorCancelled),@(NSURLErrorUserAuthenticationRequired),@(NSURLErrorServerCertificateUntrusted)]){
        assert(!AresAudioMayRetry([NSError errorWithDomain:NSURLErrorDomain code:code.integerValue userInfo:nil],1,YES,NO));
    }
    assert(AresAudioProgressDue(0,1,NO));
    assert(!AresAudioProgressDue(1,1.1,NO));
    assert(AresAudioProgressDue(1,1.25,NO));
    assert(AresAudioProgressDue(1,1.1,YES));
    assert(!AresAudioProgressDue(2,1,YES));
    puts("PASS: audio storage budget, one transient retry, rejection of authentication/cancellation and progress throttling");
    for(NSString *type in @[@"application/vnd.apple.mpegurl",@"audio/mpegurl",@"text/html",@"video/mp4"]){
        NSHTTPURLResponse *bad=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":type,@"Content-Length":@"1024"}];
        assert(!AresDirectAudioResponse(bad));
    }
    NSHTTPURLResponse *denied=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:403 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"audio/mpeg"}];
    assert(!AresDirectAudioResponse(denied));
    NSHTTPURLResponse *huge=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"audio/mpeg",@"Content-Length":@"536870913"}];
    assert(!AresDirectAudioResponse(huge));
    puts("PASS: direct HTTPS audio URL/response policy, no playlist, credentials, restrictions or oversized downloads");
}return 0;}
