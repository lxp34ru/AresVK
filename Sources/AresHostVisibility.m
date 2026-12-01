#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#include <stdatomic.h>

typedef struct {
    __unsafe_unretained NSString *selector,*abi;
    IMP replacement;
} ViewRoute;
static NSString *const BannerClass=@"_TtC8EDFalcon15PromoBannerView";
static NSString *const StoriesClass=@"_TtC17GRAspenAlderOcean19StoriesDiscoverView";
static ViewRoute bannerRoutes[]={
    {@"renderChatConversationBarWithData:widthLimit:isChatBannersVKUIEnabled:",@"v36@0:8@16d24B32",NULL},
    {@"renderChatIterativePushBarWithUserName:widthLimit:isChatBannersVKUIEnabled:",@"v36@0:8@16d24B32",NULL}
};
static ViewRoute storyRoutes[]={
    {@"configureWith:",@"v24@0:8@16",NULL},
    {@"showWithAnimated:",@"v20@0:8B16",NULL},
    {@"hideWithAnimated:animateCompletion:",@"v28@0:8B16@?20",NULL}
};
static atomic_bool enabled[2],quarantined[2];
static NSHashTable<UIView *> *changed[2];
static int Feature(NSString *f){if([f isEqualToString:@"HideChatBanner"])return 0;if([f isEqualToString:@"NoDiscoverStories"])return 1;return -1;}
static AresStatus Check(int f,ViewRoute *r,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(f==0?BannerClass:StoriesClass,r->selector,r->abi,UIView.class,&m);
    if(s!=ARES_READY)return s;
    if(r->replacement && method_getImplementation(m)!=r->replacement)return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
static BOOL BannerSafe(UIView *v){
    Method important=NULL,iterative=NULL;
    if(AresOwnMethod(BannerClass,@"isImportant",@"B16@0:8",UIView.class,&important)!=ARES_READY ||
       AresOwnMethod(BannerClass,@"isIterativeChatPush",@"B16@0:8",UIView.class,&iterative)!=ARES_READY)return NO;
    typedef BOOL(*Getter)(id,SEL);
    Getter a=(Getter)method_getImplementation(important),b=(Getter)method_getImplementation(iterative);
    // Only the explicit non-important push-promotion path, never warnings or other banners.
    return a && b && !a(v,method_getName(important)) && b(v,method_getName(iterative));
}
AresStatus AresVisibilityStatus(NSString *feature){
    int f=Feature(feature);if(f<0)return ARES_UNIMPLEMENTED;
    if(atomic_load(&quarantined[f]))return ARES_QUARANTINED;
    ViewRoute *r=f==0?bannerRoutes:storyRoutes;NSUInteger n=f==0?2:3;
    for(NSUInteger i=0;i<n;i++){AresStatus s=Check(f,&r[i],NULL);if(s!=ARES_READY)return s;}
    if(f==0){
        AresStatus s=AresOwnMethod(BannerClass,@"isImportant",@"B16@0:8",UIView.class,NULL);if(s!=ARES_READY)return s;
        s=AresOwnMethod(BannerClass,@"isIterativeChatPush",@"B16@0:8",UIView.class,NULL);if(s!=ARES_READY)return s;
    }
    return ARES_READY;
}
BOOL AresVisibilityEnabled(NSString *feature){int f=Feature(feature);return f>=0 && atomic_load(&enabled[f]) && AresVisibilityStatus(feature)==ARES_READY;}
static void Restore(int f,UIView *v){
    if(!NSThread.isMainThread || ![changed[f] containsObject:v])return;
    [changed[f] removeObject:v];if(v.hidden)v.hidden=NO;
}
static void RestoreAll(int f){
    if(!NSThread.isMainThread)return;
    for(UIView *v in changed[f].allObjects)Restore(f,v);
}
static void Apply(int f,UIView *v){
    if(!NSThread.isMainThread){if(atomic_load(&enabled[f])){atomic_store(&enabled[f],false);atomic_store(&quarantined[f],true);}return;}
    NSString *key=f==0?@"HideChatBanner":@"NoDiscoverStories";
    if(!atomic_load(&enabled[f]))return;
    if(AresVisibilityStatus(key)!=ARES_READY){atomic_store(&enabled[f],false);atomic_store(&quarantined[f],true);RestoreAll(f);return;}
    if(f==0 && !BannerSafe(v))return;
    if(!v.hidden){if(!changed[f])changed[f]=[NSHashTable weakObjectsHashTable];[changed[f] addObject:v];v.hidden=YES;}
    // Do not alter host data-source counts, constraints, or layout dimensions.
}
static AresStatus Install(int f,ViewRoute *r,NSUInteger index){
    Method m=NULL;AresStatus s=Check(f,r,&m);if(s!=ARES_READY)return s;
    if(r->replacement)return ARES_READY;
    IMP original=method_getImplementation(m),replacement=NULL;SEL sel=method_getName(m);
    if(!original)return ARES_INIT_FAILED;
    if(f==0){
        typedef void(*Fn)(id,SEL,id,double,BOOL);
        replacement=imp_implementationWithBlock(^void(UIView *v,id data,double width,BOOL flag){Restore(0,v);((Fn)original)(v,sel,data,width,flag);Apply(0,v);});
    }else if(index==0){
        typedef void(*Fn)(id,SEL,id);
        replacement=imp_implementationWithBlock(^void(UIView *v,id data){Restore(1,v);((Fn)original)(v,sel,data);Apply(1,v);});
    }else if(index==1){
        typedef void(*Fn)(id,SEL,BOOL);
        replacement=imp_implementationWithBlock(^void(UIView *v,BOOL animated){Restore(1,v);((Fn)original)(v,sel,animated);Apply(1,v);});
    }else{
        typedef void(*Fn)(id,SEL,BOOL,id);
        replacement=imp_implementationWithBlock(^void(UIView *v,BOOL animated,id completion){Restore(1,v);((Fn)original)(v,sel,animated,completion);});
    }
    if(!replacement)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);return ARES_QUARANTINED;}
    r->replacement=replacement;return ARES_READY;
}
AresState AresRequestVisibility(NSString *feature,BOOL enable){
    int f=Feature(feature);if(f<0)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!enable){atomic_store(&enabled[f],false);RestoreAll(f);return AresRequest(AresVisibilityStatus(feature),false);}
    AresStatus s=AresVisibilityStatus(feature);if(s!=ARES_READY)return AresRequest(s,true);
    ViewRoute *r=f==0?bannerRoutes:storyRoutes;NSUInteger n=f==0?2:3;
    for(NSUInteger i=0;i<n;i++){s=Install(f,&r[i],i);if(s!=ARES_READY){atomic_store(&enabled[f],false);atomic_store(&quarantined[f],true);RestoreAll(f);return AresRequest(s,true);}}
    atomic_store(&enabled[f],true);return AresRequest(ARES_READY,true);
}
void AresResetHostFeatures(void){
    AresRequestCall(NO,NO);AresRequestCall(YES,NO);
    AresRequestVisibility(@"HideChatBanner",NO);AresRequestVisibility(@"NoDiscoverStories",NO);AresRequestPlayerGesture(NO);
}
