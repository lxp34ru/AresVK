#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresHiddenViewLease.h"
#include <stdatomic.h>

typedef struct {
    __unsafe_unretained NSString *cls,*sel,*abi;
    int feature,kind;
    IMP replacement;
} Route;
static NSString *const TypingClass=@"_TtC8EDFalcon15MessagesService";
static NSString *const CameraManager=@"SideTransitionManager";
static NSString *const MainClass=@"VKMMainController";
static NSString *const BannerClass=@"_TtC8EDFalcon18MessagesBannerView";
static NSString *const PeerCell=@"_TtC8EDFalcon18PeerListBannerCell";
static Route routes[]={
    {@"_TtC8EDFalcon15MessagesService",@"reportTypingWithTextLength:forPeer:",@"v32@0:8q16@24",0,0,NULL},
    {@"SideTransitionManager",@"initiateInteractiveSwipeToSideWithRecognizer:",@"v24@0:8@16",1,1,NULL},
    {@"_TtC8EDFalcon18PeerListBannerCell",@"layoutSubviews",@"v16@0:8",2,2,NULL},
    {@"_TtC8EDFalcon18PeerListBannerCell",@"prepareForReuse",@"v16@0:8",2,3,NULL}
};
static const NSUInteger count=sizeof(routes)/sizeof(routes[0]);
static atomic_bool enabled[3],quarantine[3];
static NSHashTable<AresHiddenViewLease *> *hidden;
static int Kind(NSString *key){
    if([key isEqualToString:@"NoTyping"])return 0;
    if([key isEqualToString:@"DisableSwipeToCam"])return 1;
    if([key isEqualToString:@"HidePeerBanner"])return 2;
    return -1;
}
static AresStatus Check(Route *r,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(r->cls,r->sel,r->abi,r->feature==2?UITableViewCell.class:NSObject.class,&m);
    if(s!=ARES_READY)return s;
    if(r->replacement && method_getImplementation(m)!=r->replacement)return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
static AresStatus Status(int k){
    if(k<0)return ARES_UNIMPLEMENTED;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(atomic_load(&quarantine[k]))return ARES_QUARANTINED;
    for(NSUInteger i=0;i<count;i++)if(routes[i].feature==k){
        AresStatus s=Check(&routes[i],NULL);if(s!=ARES_READY)return s;
    }
    if(k==1){
        AresStatus s=AresOwnMethod(CameraManager,@"mainController",@"@16@0:8",NSObject.class,NULL);
        if(s!=ARES_READY)return s;
        return AresOwnMethod(MainClass,@"leftCameraTransitionManager",@"@16@0:8",UIViewController.class,NULL);
    }
    if(k==2)for(NSString *sel in @[@"isImportant",@"isIterativeChatPush"]){
        AresStatus s=AresOwnMethod(BannerClass,sel,@"B16@0:8",UIView.class,NULL);if(s!=ARES_READY)return s;
    }
    return ARES_READY;
}
AresStatus AresHostControlsStatus(NSString *key){return Status(Kind(key));}
BOOL AresHostControlsEnabled(NSString *key){int k=Kind(key);return k>=0 && atomic_load(&enabled[k]) && Status(k)==ARES_READY;}
static id Get(id target,NSString *name,NSString *selector,Class base){
    if(!target || ![NSStringFromClass(object_getClass(target)) isEqualToString:name])return nil;
    Method m=NULL;if(AresOwnMethod(name,selector,@"@16@0:8",base,&m)!=ARES_READY)return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static BOOL IsCameraPan(id manager,id recognizer){
    if(!NSThread.isMainThread || !atomic_load(&enabled[1]) || Status(1)!=ARES_READY ||
       ![recognizer isKindOfClass:UIPanGestureRecognizer.class])return NO;
    id main=Get(manager,CameraManager,@"mainController",NSObject.class);
    if(!main || Get(main,MainClass,@"leftCameraTransitionManager",UIViewController.class)!=manager)return NO;
    UIViewController *vc=main;
    UIView *view=((UIGestureRecognizer *)recognizer).view;
    return vc.viewIfLoaded.window && view && view.window==vc.viewIfLoaded.window &&
      (view==vc.viewIfLoaded || [view isDescendantOfView:vc.viewIfLoaded]);
}
static BOOL IsPromotion(UIView *v){
    if(![NSStringFromClass(object_getClass(v)) isEqualToString:BannerClass])return NO;
    Method important=NULL,push=NULL;
    if(AresOwnMethod(BannerClass,@"isImportant",@"B16@0:8",UIView.class,&important)!=ARES_READY ||
       AresOwnMethod(BannerClass,@"isIterativeChatPush",@"B16@0:8",UIView.class,&push)!=ARES_READY)return NO;
    return !((BOOL(*)(id,SEL))method_getImplementation(important))(v,method_getName(important)) &&
       ((BOOL(*)(id,SEL))method_getImplementation(push))(v,method_getName(push));
}
static void Restore(AresHiddenViewLease *lease){
    if(!NSThread.isMainThread || !lease)return;
    [hidden removeObject:lease];[lease restore];
}
static void RestoreCell(UITableViewCell *cell){
    if(!NSThread.isMainThread)return;
    // Restore before native rendering, including detached or reparented views.
    for(AresHiddenViewLease *lease in hidden.allObjects){
        UIView *owner=lease.owner,*view=lease.view;
        if(!owner || !view || owner==cell || [view isDescendantOfView:cell] ||
           ![view isDescendantOfView:owner])Restore(lease);
    }
}
static void RestoreAll(void){
    if(!NSThread.isMainThread)return;
    for(AresHiddenViewLease *lease in hidden.allObjects)Restore(lease);
}
static void HidePromotions(UITableViewCell *cell){
    if(!NSThread.isMainThread){
        if(atomic_exchange(&enabled[2],false)){
            atomic_store(&quarantine[2],true);
            dispatch_async(dispatch_get_main_queue(),^{RestoreAll();});
        }
        return;
    }
    if(!atomic_load(&enabled[2]))return;
    if(Status(2)!=ARES_READY){atomic_store(&enabled[2],false);atomic_store(&quarantine[2],true);RestoreAll();return;}
    if(!cell.window || cell.window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       cell.selected || cell.highlighted || ![NSStringFromClass(object_getClass(cell)) isEqualToString:PeerCell])return;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:cell.contentView],*candidates=[NSMutableArray array];
    // Collect the complete bounded subtree before changing any visibility.
    for(NSUInteger i=0;i<queue.count;i++){
        UIView *v=queue[i];
        if([NSStringFromClass(object_getClass(v)) isEqualToString:BannerClass]){
            AresHiddenViewLease *prior=[AresHiddenViewLease leaseForView:v];
            if(prior)Restore(prior);
            if(IsPromotion(v) && !v.hidden)[candidates addObject:v];
            continue;
        }
        if(queue.count+v.subviews.count>128)return;
        [queue addObjectsFromArray:v.subviews];
    }
    if(!hidden)hidden=[NSHashTable weakObjectsHashTable];
    for(UIView *v in candidates){
        if(!IsPromotion(v) || ![v isDescendantOfView:cell.contentView])continue;
        AresHiddenViewLease *lease=[AresHiddenViewLease acquireForOwner:cell view:v];
        if(lease)[hidden addObject:lease];
    }
}
static AresStatus Install(Route *r){
    Method m=NULL;AresStatus s=Check(r,&m);if(s!=ARES_READY)return s;
    if(r->replacement)return ARES_READY;
    IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return ARES_INIT_FAILED;
    IMP replacement=NULL;
    switch(r->kind){
        case 0:
            replacement=imp_implementationWithBlock(^void(id service,int64_t length,id peer){
                BOOL exact=[NSStringFromClass(object_getClass(service)) isEqualToString:TypingClass];
                if(AresSuppressTypingReport(atomic_load(&enabled[0]),exact,length))return;
                ((void(*)(id,SEL,int64_t,id))original)(service,selector,length,peer);
            });break;
        case 1:
            replacement=imp_implementationWithBlock(^void(id manager,id recognizer){
                if(IsCameraPan(manager,recognizer))return;
                ((void(*)(id,SEL,id))original)(manager,selector,recognizer);
            });break;
        case 2:
            replacement=imp_implementationWithBlock(^void(UITableViewCell *cell){
                RestoreCell(cell);((void(*)(id,SEL))original)(cell,selector);HidePromotions(cell);
            });break;
        case 3:
            replacement=imp_implementationWithBlock(^void(UITableViewCell *cell){
                RestoreCell(cell);((void(*)(id,SEL))original)(cell,selector);
            });break;
    }
    if(!replacement)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);return ARES_QUARANTINED;}
    r->replacement=replacement;return ARES_READY;
}
AresState AresRequestHostControls(NSString *key,BOOL on){
    int k=Kind(key);if(k<0)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){atomic_store(&enabled[k],false);if(k==2)RestoreAll();return AresRequest(Status(k),false);}
    AresStatus s=Status(k);if(s!=ARES_READY)return AresRequest(s,true);
    for(NSUInteger i=0;i<count;i++)if(routes[i].feature==k){
        s=Install(&routes[i]);if(s!=ARES_READY){atomic_store(&enabled[k],false);atomic_store(&quarantine[k],true);if(k==2)RestoreAll();return AresRequest(s,true);}
    }
    atomic_store(&enabled[k],true);return AresRequest(ARES_READY,true);
}
