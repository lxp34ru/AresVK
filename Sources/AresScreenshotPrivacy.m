#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import <objc/runtime.h>
#include <stdatomic.h>

static NSString *const ProtectorClass=@"_TtC8EDFalcon23ViewScreenshotProtector";
static NSString *const ChatClass=@"ChatController";
static atomic_bool enabled, quarantined;
static IMP replacement, withoutNotifications;

AresStatus AresScreenshotPrivacyStatus(void){
    if(atomic_load(&quarantined))return ARES_QUARANTINED;
    Method subscribe=NULL,protect=NULL,accessor=NULL;
    AresStatus s=AresOwnMethod(ProtectorClass,@"subscribeForScreenshotNotificationsWithView:",@"v24@0:8@16",NSObject.class,&subscribe);
    if(s!=ARES_READY)return s;
    s=AresOwnMethod(ProtectorClass,@"protectWithoutNotificationsWithView:",@"v24@0:8@16",NSObject.class,&protect);
    if(s!=ARES_READY)return s;
    s=AresOwnMethod(ChatClass,@"viewScreenshotProtector",@"@16@0:8",UIViewController.class,&accessor);
    if(s!=ARES_READY)return s;
    if(replacement && method_getImplementation(subscribe)!=replacement)return ARES_QUARANTINED;
    if(withoutNotifications && method_getImplementation(protect)!=withoutNotifications)return ARES_QUARANTINED;
    return ARES_READY;
}
BOOL AresScreenshotPrivacyEnabled(void){
    return atomic_load(&enabled) && AresScreenshotPrivacyStatus()==ARES_READY;
}
static BOOL IsOwnChatProtector(id protector,UIView *view){
    if(!NSThread.isMainThread || ![view isKindOfClass:UIView.class] || !view.window)return NO;
    UIViewController *p=AresVisiblePresenter();
    if(!p || ![NSStringFromClass(object_getClass(p)) isEqualToString:ChatClass])return NO;
    UIView *root=p.viewIfLoaded;
    if(!root || !root.window || (view!=root && ![view isDescendantOfView:root]))return NO;
    Method accessor=NULL;
    if(AresOwnMethod(ChatClass,@"viewScreenshotProtector",@"@16@0:8",UIViewController.class,&accessor)!=ARES_READY)return NO;
    id candidate=((id (*)(id,SEL))method_getImplementation(accessor))(p,method_getName(accessor));
    return candidate==protector;
}
AresState AresRequestScreenshotPrivacy(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){atomic_store(&enabled,false);return AresRequest(AresScreenshotPrivacyStatus(),false);}
    AresStatus s=AresScreenshotPrivacyStatus();if(s!=ARES_READY)return AresRequest(s,true);
    if(!replacement){
        Method m=NULL,p=NULL;
        s=AresOwnMethod(ProtectorClass,@"subscribeForScreenshotNotificationsWithView:",@"v24@0:8@16",NSObject.class,&m);
        if(s!=ARES_READY)return AresRequest(s,true);
        s=AresOwnMethod(ProtectorClass,@"protectWithoutNotificationsWithView:",@"v24@0:8@16",NSObject.class,&p);
        if(s!=ARES_READY)return AresRequest(s,true);
        IMP previous=method_getImplementation(m),alternate=method_getImplementation(p);SEL sel=method_getName(m),altSel=method_getName(p);
        if(!previous || !alternate)return AresRequest(ARES_INIT_FAILED,true);
        IMP hook=imp_implementationWithBlock(^void(id protector,UIView *view){
            if(atomic_load(&enabled) && IsOwnChatProtector(protector,view)){
                if(AresScreenshotPrivacyStatus()==ARES_READY){
                    ((void(*)(id,SEL,id))alternate)(protector,altSel,view);
                    return;
                }
                atomic_store(&enabled,false);atomic_store(&quarantined,true);
            }
            ((void(*)(id,SEL,id))previous)(protector,sel,view);
        });
        if(!hook)return AresRequest(ARES_INIT_FAILED,true);
        if(!AresInstallIMP(m,previous,hook)){
            imp_removeBlock(hook);atomic_store(&quarantined,true);
            return AresRequest(ARES_QUARANTINED,true);
        }
        replacement=hook;withoutNotifications=alternate;
    }
    atomic_store(&enabled,true);return AresRequest(ARES_READY,true);
}
