#import "AresHost.h"
#import "AresHostBrand.h"
#import "AresTranslationBridge.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresVideoPhotosExport.h"
#import "AresBarItemLease.h"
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
    if(!NSThread.isMainThread){if(atomic_exchange(&enabled[f],false)){atomic_store(&quarantined[f],true);dispatch_async(dispatch_get_main_queue(),^{RestoreAll(f);});}return;}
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
// Only native bar buttons whose exact target and action match known call methods.
// Custom views, primary actions, menus and unrelated navigation items are left untouched.
static BOOL buttonEnabled[2],buttonQuarantined;
static IMP buttonUpdateReplacement;
static NSHashTable<AresBarItemLease *> *hiddenButtons[2];
static NSString *const buttonController=@"ChatController";
static int CallButtonKind(UIBarButtonItem *item){
    if(!item || item.customView || item.primaryAction || item.menu || !item.target || !item.action)return -1;
    NSString *name=NSStringFromClass(object_getClass(item.target));
    NSString *action=NSStringFromSelector(item.action);
    BOOL audio=[action isEqualToString:@"audioCall"],video=[action isEqualToString:@"videoCall"];
    if(!audio && !video)return -1;
    BOOL user=[name isEqualToString:@"_TtC8EDFalcon30UserConversationNavigationItem"];
    BOOL contact=[name isEqualToString:@"_TtC8EDFalcon33ContactConversationNavigationItem"];
    BOOL chat=[name isEqualToString:@"_TtC8EDFalcon30ChatConversationNavigationItem"];
    if(!(user || contact || (chat && audio)))return -1;
    if(AresOwnMethod(name,action,@"v16@0:8",UINavigationItem.class,NULL)!=ARES_READY)return -1;
    return video?1:0;
}
static void RestoreCallButton(AresBarItemLease *lease){
    if(!NSThread.isMainThread || !lease || lease.kind>1)return;
    [hiddenButtons[lease.kind] removeObject:lease];[lease restore];
}
static void RestoreCallButtons(int kind){
    if(!NSThread.isMainThread)return;
    for(AresBarItemLease *lease in hiddenButtons[kind].allObjects)RestoreCallButton(lease);
}
static NSArray<UIBarButtonItem *> *CallButtons(UIViewController *vc){
    return [(vc.navigationItem.leftBarButtonItems?:@[]) arrayByAddingObjectsFromArray:(vc.navigationItem.rightBarButtonItems?:@[])];
}
static void RestoreNavigationItems(UINavigationItem *owner){
    if(!NSThread.isMainThread || !owner)return;
    for(int k=0;k<2;k++)for(AresBarItemLease *lease in hiddenButtons[k].allObjects){
        UINavigationItem *old=lease.owner;UIBarButtonItem *item=lease.item;
        if(!old || !item || old==owner || ![AresBarItemLease owner:old containsItem:item] ||
           [AresBarItemLease owner:owner containsItem:item])RestoreCallButton(lease);
    }
}
AresStatus AresCallButtonStatus(BOOL video){
    if(buttonQuarantined)return ARES_QUARANTINED;
    if(![UIBarButtonItem instancesRespondToSelector:@selector(setHidden:)] ||
       ![UIBarButtonItem instancesRespondToSelector:@selector(isHidden)])return ARES_METHOD_MISSING;
    Method m=NULL;AresStatus s=AresOwnMethod(buttonController,@"navigationItemDidUpdate",@"v16@0:8",UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    if(buttonUpdateReplacement && method_getImplementation(m)!=buttonUpdateReplacement)return ARES_QUARANTINED;
    return ARES_READY;
}
BOOL AresCallButtonEnabled(BOOL video){return buttonEnabled[video?1:0] && AresCallButtonStatus(video)==ARES_READY;}
static void ApplyCallButtons(UIViewController *vc){
    if(!NSThread.isMainThread)return;
    if(!buttonEnabled[0] && !buttonEnabled[1])return;
    if(AresCallButtonStatus(NO)!=ARES_READY){
        buttonEnabled[0]=buttonEnabled[1]=NO;buttonQuarantined=YES;
        RestoreCallButtons(0);RestoreCallButtons(1);return;
    }
    if(![NSStringFromClass(object_getClass(vc)) isEqualToString:buttonController] ||
       !vc.viewIfLoaded.window || vc.viewIfLoaded.window.windowScene.activationState!=UISceneActivationStateForegroundActive)return;
    UINavigationItem *owner=vc.navigationItem;
    for(UIBarButtonItem *item in CallButtons(vc)){
        int k=CallButtonKind(item);
        AresBarItemLease *prior=[AresBarItemLease leaseForItem:item];
        if(prior && (prior.owner!=owner || k<0 || prior.kind!=(NSUInteger)k || !buttonEnabled[k] || !item.hidden)){
            RestoreCallButton(prior);prior=nil;
        }
        if(prior || k<0 || !buttonEnabled[k] || item.hidden)continue;
        if(!hiddenButtons[k])hiddenButtons[k]=[NSHashTable weakObjectsHashTable];
        AresBarItemLease *lease=[AresBarItemLease acquireForOwner:owner item:item kind:(NSUInteger)k];
        if(lease)[hiddenButtons[k] addObject:lease];
    }
}
AresState AresRequestCallButton(BOOL video,BOOL on){
    int k=video?1:0;
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){buttonEnabled[k]=NO;RestoreCallButtons(k);return AresRequest(AresCallButtonStatus(video),false);}
    AresStatus s=AresCallButtonStatus(video);if(s!=ARES_READY)return AresRequest(s,true);
    if(!buttonUpdateReplacement){
        Method m=NULL;s=AresOwnMethod(buttonController,@"navigationItemDidUpdate",@"v16@0:8",UIViewController.class,&m);
        if(s!=ARES_READY)return AresRequest(s,true);
        IMP original=method_getImplementation(m);SEL selector=method_getName(m);
        if(!original)return AresRequest(ARES_INIT_FAILED,true);
        IMP replacement=imp_implementationWithBlock(^void(UIViewController *vc){
            if(!NSThread.isMainThread){
                dispatch_async(dispatch_get_main_queue(),^{
                    buttonEnabled[0]=buttonEnabled[1]=NO;buttonQuarantined=YES;
                    RestoreCallButtons(0);RestoreCallButtons(1);
                });
                ((void(*)(id,SEL))original)(vc,selector);return;
            }
            BOOL exact=[NSStringFromClass(object_getClass(vc)) isEqualToString:buttonController];
            if(exact)RestoreNavigationItems(vc.navigationItem);
            ((void(*)(id,SEL))original)(vc,selector);
            if(exact)ApplyCallButtons(vc);
        });
        if(!replacement)return AresRequest(ARES_INIT_FAILED,true);
        if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);buttonQuarantined=YES;return AresRequest(ARES_QUARANTINED,true);}
        buttonUpdateReplacement=replacement;
    }
    buttonEnabled[k]=YES;
    UIViewController *p=AresVisiblePresenter();
    if([NSStringFromClass(object_getClass(p)) isEqualToString:buttonController])ApplyCallButtons(p);
    return AresRequest(ARES_READY,true);
}
void AresResetHostFeatures(void){
    AresRequestVoiceDownload(NO);
    AresResetHostVideoExport();
    AresRequestPollResults(NO);
    AresRequestNativeVideoProgress(NO);
    AresRequestSendGraffiti(NO);
    AresResetHostBrand();
    AresCancelAuthorizedVideoPhotosExport();
    AresRequestCall(NO,NO);AresRequestCall(YES,NO);AresRequestCallButton(NO,NO);AresRequestCallButton(YES,NO);
    AresRequestVisibility(@"HideChatBanner",NO);AresRequestVisibility(@"NoDiscoverStories",NO);AresRequestPlayerGesture(NO);
    AresRequestStoryVisibility(@"FeedNoStoryBanner",NO);AresRequestStoryVisibility(@"NoCreateStory",NO);AresRequestMusicDownload(NO);
    AresRequestHostLinks(@"AddCbAction",NO);AresRequestHostLinks(@"SafariRedirect",NO);AresRequestHostLinks(@"AutoCheckCb",NO);
    AresRequestHostControls(@"NoTyping",NO);AresRequestHostControls(@"DisableSwipeToCam",NO);AresRequestHostControls(@"HidePeerBanner",NO);
    AresRequestScreenshotPrivacy(NO);AresRequestBackgroundSupport(NO);AresRequestAutoCache(NO);AresResetHostLists();AresResetHostFeed();AresResetHostProfile();AresResetHostExtras();AresResetHostTabSettings();AresRequestWidgets(NO);AresRequestTracking(NO);AresResetTranslationLanguage();AresRequestGraffiti(NO);AresRequestPhotoExport(NO);AresRequestStoryExport(NO);
}
