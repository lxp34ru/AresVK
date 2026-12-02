#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresFeedPolicy.h"
#import "AresFeedProjection.h"
#import <objc/runtime.h>
#include <stdatomic.h>
#include "AresFeedMarkerPolicy.h"
#import <os/lock.h>
#include <string.h>

static NSString *const MainFeed=@"pX6gnW2tvtePnkPLoS1JaSB02PXdFI1l";
static NSString *const Item=@"FeedItem";
static NSString *const Legacy=@"VKFeedLegacyBlock";
typedef struct { __unsafe_unretained NSString *cls,*selector,*abi; uint32_t mask; IMP hook; Method installedMethod; } Route;
static Route routes[]={
    {@"GAwXjI7NTU0JkDNUZhVbsxODxKHnonZ2",@"feedItemsWithData:startIndex:context:",@"@40@0:8@16q24@32",0,NULL,NULL},
    {@"q1bDrEOwlV2ELWoa75dZD2wu3E1TA1IT",@"feedItemsWithData:startIndex:context:",@"@40@0:8@16q24@32",0,NULL,NULL},
    {@"_TtC8JPQuartz31FeedRecommendedUsersBlockParser",@"itemFor:",@"@24@0:8@16",ARES_FEED_FRIENDS,NULL,NULL},
    {@"_TtC14VZMistralFrost34FeedRecommendedMiniAppsBlockParser",@"itemFor:",@"@24@0:8@16",ARES_FEED_MINIAPPS,NULL,NULL},
    {@"_TtC14VZMistralFrost34FeedRecommendedMiniAppsBlockParser",@"initWithIsGames:session:",@"@28@0:8B16@20",ARES_FEED_MINIAPPS,NULL,NULL}
};
static const NSUInteger count=sizeof(routes)/sizeof(routes[0]);
static atomic_uint enabled;
static atomic_bool quarantined;
static atomic_uint_fast64_t generation;
// All writes occur on the main queue; odd generation marks a policy update.
static void BeginUpdate(void){atomic_fetch_add(&generation,1);}
static void EndUpdate(void){atomic_fetch_add(&generation,1);}
static Method feedMethod,contentMethod;
static IMP feedGetter,contentGetter;
static Class itemClass,legacyClass,mainClass;
static Class typedClasses[4];
static uint32_t typedMasks[4];
static char ParsedMarker,ServicesParserMarker;
static os_unfair_lock markerLock=OS_UNFAIR_LOCK_INIT;
typedef struct { uint64_t stamp; uint32_t mask,reserved; } ParserMark;
// Objective-C init-family convention: consumed self, retained result.
typedef id (*AresMiniAppsInitIMP)(id __attribute__((ns_consumed)),SEL,BOOL,id) __attribute__((ns_returns_retained));
static AresMiniAppsInitIMP miniAppsInitOriginal;
static Class miniAppsParserClass;
static id AresMiniAppsInit(id parser __attribute__((ns_consumed)),SEL selector,BOOL isGames,id session) __attribute__((ns_returns_retained));
static id AresMiniAppsInit(id parser __attribute__((ns_consumed)),SEL selector,BOOL isGames,id session){
    id result=miniAppsInitOriginal(parser,selector,isGames,session);
    if(result && object_getClass(result)==miniAppsParserClass)objc_setAssociatedObject(result,&ServicesParserMarker,@(!isGames),OBJC_ASSOCIATION_RETAIN);
    return result;
}
static NSString *const Framework=@"KUCedar.framework/KUCedar";
static NSString *const UUID=@"f98257a747f335d584bf1b90c447cb59";
static uint32_t Mask(NSString *key){
    if([key isEqualToString:@"FeedNoFriends"])return ARES_FEED_FRIENDS;
    if([key isEqualToString:@"FeedNoMiniApps"])return ARES_FEED_MINIAPPS;
    if([key isEqualToString:@"FeedNoClips"])return ARES_FEED_CLIPS;
    if([key isEqualToString:@"FeedNoVKVids"])return ARES_FEED_VIDEOS;
    if([key isEqualToString:@"NoAds"])return ARES_FEED_ADS;
    return 0;
}
BOOL AresHostFeedFeature(NSString *key){return [key isEqualToString:@"FeedNoCreators"] || Mask(key)!=0;}
static AresStatus Check(Route *r,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(r->cls,r->selector,r->abi,NSObject.class,&m);
    if(s!=ARES_READY)return s;
    if(r->hook && method_getImplementation(m)!=r->hook)return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
static AresStatus Status(uint32_t mask){
    if(!mask)return ARES_UNIMPLEMENTED;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(atomic_load(&quarantined))return ARES_QUARANTINED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    if(feedGetter && (!feedMethod || !contentMethod || method_getImplementation(feedMethod)!=feedGetter || method_getImplementation(contentMethod)!=contentGetter))return ARES_QUARANTINED;
    for(NSUInteger i=0;i<count;i++)if(!routes[i].mask || routes[i].mask==mask){
        AresStatus s=Check(&routes[i],NULL);if(s!=ARES_READY)return s;
    }
    AresStatus s=AresOwnMethod(Item,@"feed",@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    s=AresOwnMethod(Legacy,@"content",@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    if(mask==ARES_FEED_CLIPS || mask==ARES_FEED_VIDEOS){
        NSString *name=mask==ARES_FEED_CLIPS?@"_TtC7KUCedar14FeedClipsBlock":@"_TtC7KUCedar26FeedVideosRecommendedBlock";
        Class c=objc_lookUpClass(name.UTF8String);
        if(!c)return ARES_CLASS_MISSING;
        if(!AresVerifiedClassImage(c,Framework,UUID))return ARES_HOST_CHANGED;
    }
    return ARES_READY;
}
AresStatus AresHostFeedStatus(NSString *key){return [key isEqualToString:@"FeedNoCreators"]?AresCreatorsStatus():Status(Mask(key));}
BOOL AresHostFeedEnabled(NSString *key){if([key isEqualToString:@"FeedNoCreators"])return AresCreatorsEnabled();uint32_t mask=Mask(key);return mask && (atomic_load(&enabled)&mask) && Status(mask)==ARES_READY;}
// Background parsers must not use AresOwnMethod (main-queue only).
// Methods and IMPs are published before enabled becomes nonzero. No route
// is rewritten after publication; new routes are published before their mask.
static BOOL OwnershipIntact(uint32_t flags){
    if(atomic_load(&quarantined) || !feedMethod || !contentMethod || !feedGetter || !contentGetter ||
       method_getImplementation(feedMethod)!=feedGetter || method_getImplementation(contentMethod)!=contentGetter)return NO;
    for(NSUInteger i=0;i<count;i++){
        Route *r=&routes[i];
        if(r->mask && !(flags&r->mask))continue;
        if(!r->installedMethod || !r->hook || method_getImplementation(r->installedMethod)!=r->hook)return NO;
    }
    return YES;
}
static uint32_t KnownType(id obj){
    if(!obj)return 0;
    Class cls=object_getClass(obj);
    // Exact class identity; never classify arbitrary content by its user-visible title.
    const char *name=class_getName(cls);
    uint32_t mask=AresFeedClassMask(name);
    if(mask==ARES_FEED_FRIENDS || (mask==ARES_FEED_ADS && !strcmp(name,"VKFeedAds")))return mask;
    for(unsigned i=0;i<4;i++)if(typedClasses[i] && cls==typedClasses[i])return typedMasks[i];
    return 0;
}
static BOOL ReadParserMark(id obj,ParserMark *mark){
    NSData *tag=obj?objc_getAssociatedObject(obj,&ParsedMarker):nil;
    if(![tag isKindOfClass:NSData.class] || tag.length!=sizeof(*mark))return NO;
    [tag getBytes:mark length:sizeof(*mark)];return YES;
}
static uint32_t ParserMask(id obj,uint64_t stamp){
    ParserMark mark={0};
    return ReadParserMark(obj,&mark)?AresFeedCurrentParserMask(mark.mask,mark.stamp,stamp):0;
}
static void RecordParserMask(id result,uint32_t observed,unsigned flags,uint64_t stamp){
    if(!result || !AresFeedSnapshotValid(flags,atomic_load(&enabled),stamp,atomic_load(&generation),OwnershipIntact(flags)))return;
    // Serialize only our immutable associated metadata, never native parser
    // calls. A reused object with contradictory observations stays unknown.
    os_unfair_lock_lock(&markerLock);
    if(AresFeedSnapshotValid(flags,atomic_load(&enabled),stamp,atomic_load(&generation),true)){
        ParserMark previous={0};
        BOOL found=ReadParserMark(result,&previous);
        ParserMark next={stamp,AresFeedMergeParserMask(previous.mask,found && previous.stamp==stamp,observed),0};
        objc_setAssociatedObject(result,&ParsedMarker,[NSData dataWithBytes:&next length:sizeof(next)],OBJC_ASSOCIATION_RETAIN);
    }
    os_unfair_lock_unlock(&markerLock);
}
static uint32_t ItemMask(id wrapper,uint64_t stamp){
    if(object_getClass(wrapper)!=itemClass || !feedGetter || method_getImplementation(feedMethod)!=feedGetter)return 0;
    id model=((id(*)(id,SEL))feedGetter)(wrapper,method_getName(feedMethod));
    uint32_t mask=KnownType(model)|ParserMask(model,stamp)|ParserMask(wrapper,stamp);
    if(model && object_getClass(model)==legacyClass && contentGetter && method_getImplementation(contentMethod)==contentGetter){
        id content=((id(*)(id,SEL))contentGetter)(model,method_getName(contentMethod));
        mask|=KnownType(content)|ParserMask(content,stamp);
    }
    return mask;
}
static id Filter(id model,id result,unsigned flags,uint64_t stamp){
    // Keep host parser threading untouched. The published route metadata is
    // read only for already enabled routes; each installed route is immutable.
    if(!flags || (stamp&1u) || !model || !mainClass || ![model isKindOfClass:mainClass] || ![result isKindOfClass:NSArray.class])return result;
    if(!AresFeedSnapshotValid(flags,atomic_load(&enabled),stamp,atomic_load(&generation),OwnershipIntact(flags)))return result;
    NSArray *source=result;
    NSArray *projected=AresProjectFeedPage(source,itemClass,flags,^uint32_t(id item){return ItemMask(item,stamp);});
    if(projected==source || !AresFeedSnapshotValid(flags,atomic_load(&enabled),stamp,atomic_load(&generation),OwnershipIntact(flags)))return result;
    return projected;
}
static AresStatus Install(Route *r){
    Method m=NULL;AresStatus s=Check(r,&m);if(s!=ARES_READY)return s;
    if(r->hook)return ARES_READY;
    IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return ARES_INIT_FAILED;
    IMP hook=NULL;
    if(!r->mask)hook=imp_implementationWithBlock(^id(id model,id data,NSInteger start,id context){
        uint64_t stamp=atomic_load(&generation);unsigned flags=atomic_load(&enabled);
        id result=((id(*)(id,SEL,id,NSInteger,id))original)(model,selector,data,start,context);
        return Filter(model,result,flags,stamp);
    });
    else if([r->selector isEqualToString:@"initWithIsGames:session:"]){
        miniAppsParserClass=objc_lookUpClass(r->cls.UTF8String);
        miniAppsInitOriginal=(AresMiniAppsInitIMP)original;
        hook=(IMP)AresMiniAppsInit;
    }else{
        uint32_t mask=r->mask;Class exact=objc_lookUpClass(r->cls.UTF8String);
        hook=imp_implementationWithBlock(^id(id parser,id data){
            uint64_t stamp=atomic_load(&generation);unsigned flags=atomic_load(&enabled);
            id result=((id(*)(id,SEL,id))original)(parser,selector,data);
            // Record only successful exact-parser outputs with a stable policy.
            // Games/unknown or disabled routes contribute an ambiguous observation
            // rather than inheriting an earlier recommendation tag.
            if(result && object_getClass(parser)==exact && flags && !(stamp&1u)){
                BOOL service=mask!=ARES_FEED_MINIAPPS || [objc_getAssociatedObject(parser,&ServicesParserMarker) boolValue];
                RecordParserMask(result,((flags&mask) && service)?mask:0,flags,stamp);
            }
            return result;
        });
    }
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,hook)){if(hook!=(IMP)AresMiniAppsInit)imp_removeBlock(hook);return ARES_QUARANTINED;}
    r->hook=hook;r->installedMethod=m;return ARES_READY;
}
AresState AresRequestHostFeed(NSString *key,BOOL on){
    if([key isEqualToString:@"FeedNoCreators"])return AresRequestCreators(on);
    uint32_t mask=Mask(key);if(!mask)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){BeginUpdate();atomic_fetch_and(&enabled,~mask);EndUpdate();return AresRequest(Status(mask),false);}
    AresStatus s=Status(mask);if(s!=ARES_READY)return AresRequest(s,true);
    if(!feedGetter){
        s=AresOwnMethod(Item,@"feed",@"@16@0:8",NSObject.class,&feedMethod);if(s!=ARES_READY)return AresRequest(s,true);
        s=AresOwnMethod(Legacy,@"content",@"@16@0:8",NSObject.class,&contentMethod);if(s!=ARES_READY)return AresRequest(s,true);
        itemClass=objc_lookUpClass(Item.UTF8String);legacyClass=objc_lookUpClass(Legacy.UTF8String);
        mainClass=objc_lookUpClass(MainFeed.UTF8String);
        if(!itemClass || !legacyClass || !mainClass)return AresRequest(ARES_CLASS_MISSING,true);
        contentGetter=method_getImplementation(contentMethod);feedGetter=method_getImplementation(feedMethod);
        NSArray *names=@[@"_TtC7KUCedar14FeedClipsBlock",@"_TtC7KUCedar26FeedVideosRecommendedBlock",@"_TtC7KUCedar14VKFeedAdsBlock"];
        for(NSUInteger i=0;i<names.count;i++){
            Class c=objc_lookUpClass([names[i] UTF8String]);
            if(c && AresVerifiedClassImage(c,Framework,UUID)){typedClasses[i]=c;typedMasks[i]=AresFeedClassMask(class_getName(c));}
        }
    }
    BeginUpdate();
    for(NSUInteger i=0;i<count;i++)if(!routes[i].mask || routes[i].mask==mask){
        s=Install(&routes[i]);if(s!=ARES_READY){atomic_store(&enabled,0);atomic_store(&quarantined,true);EndUpdate();return AresRequest(s,true);}
    }
    atomic_fetch_or(&enabled,mask);EndUpdate();return AresRequest(ARES_READY,true);
}
void AresResetHostFeed(void){if(!NSThread.isMainThread)return;BeginUpdate();atomic_store(&enabled,0);EndUpdate();AresRequestCreators(NO);}
