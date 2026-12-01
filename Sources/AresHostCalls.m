#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#include <stdint.h>
#include <stdatomic.h>

typedef struct {
    __unsafe_unretained NSString *name,*selector,*abi;
    int mode; // 0 audio, 1 video, 2 shared invitation
    IMP replacement;
} CallRoute;
static CallRoute routes[]={
    {@"_TtC8EDFalcon30UserConversationNavigationItem",@"audioCall",@"v16@0:8",0,NULL},
    {@"_TtC8EDFalcon30UserConversationNavigationItem",@"videoCall",@"v16@0:8",1,NULL},
    {@"_TtC8EDFalcon33ContactConversationNavigationItem",@"audioCall",@"v16@0:8",0,NULL},
    {@"_TtC8EDFalcon33ContactConversationNavigationItem",@"videoCall",@"v16@0:8",1,NULL},
    {@"_TtC8EDFalcon30ChatConversationNavigationItem",@"audioCall",@"v16@0:8",0,NULL},
    {@"ChatController",@"callInviteViewController:didSelectStartCallForPeerId:userIds:video:",@"v44@0:8@16q24@32B40",2,NULL}
};
static const NSUInteger routeCount=sizeof(routes)/sizeof(routes[0]);
static atomic_bool enabled[2],quarantine[2];
static BOOL pending;
static unsigned bypassDepth;
static AresStatus Check(CallRoute *r,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(r->name,r->selector,r->abi,r->mode==2?UIViewController.class:UINavigationItem.class,&m);
    if(s!=ARES_READY)return s;
    if(r->replacement && method_getImplementation(m)!=r->replacement)return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
AresStatus AresCallStatusForVideo(BOOL video){
    int f=video?1:0;
    if(atomic_load(&quarantine[f]))return ARES_QUARANTINED;
    for(NSUInteger i=0;i<routeCount;i++)if(routes[i].mode==f || routes[i].mode==2){
        AresStatus s=Check(&routes[i],NULL);if(s!=ARES_READY)return s;
    }
    return ARES_READY;
}
AresStatus AresCallStatus(void){
    AresStatus a=AresCallStatusForVideo(NO);return a==ARES_READY?AresCallStatusForVideo(YES):a;
}
BOOL AresCallEnabled(BOOL video){return atomic_load(&enabled[video?1:0]) && AresCallStatusForVideo(video)==ARES_READY;}
static void Quarantine(BOOL video){int f=video?1:0;atomic_store(&enabled[f],false);atomic_store(&quarantine[f],true);}
static BOOL IsItemPresenter(UIViewController *p,UINavigationItem *item){
    if(!p || !item)return NO;
    UIViewController *vc=p;
    for(unsigned i=0;i<8 && vc;i++,vc=vc.parentViewController)if(vc.navigationItem==item)return YES;
    return NO;
}
static void Failure(BOOL video){
    Quarantine(video);
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || [p isKindOfClass:UIAlertController.class])return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Не удалось подтвердить звонок" message:@"Функция отключена. Попробуйте ещё раз." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
static void RunAfterDismiss(BOOL video,__weak UIViewController *p,BOOL (^valid)(void),void (^invoke)(void),unsigned attempts){
    UIViewController *vc=p;
    if(!vc || !vc.viewIfLoaded.window || vc.isBeingDismissed || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || !AresCallEnabled(video)){
        pending=NO;return;
    }
    if(vc.presentedViewController){
        if(!attempts){pending=NO;Failure(video);return;}
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{RunAfterDismiss(video,p,valid,invoke,attempts-1);});return;
    }
    pending=NO;
    if(!valid()){Failure(video);return;}
    bypassDepth++;invoke();bypassDepth--;
}
static void Confirm(BOOL video,UIViewController *p,BOOL (^valid)(void),void (^invoke)(void)){
    if(pending)return;
    if(!p || !p.viewIfLoaded.window || p.presentedViewController || p.isBeingDismissed || [p isKindOfClass:UIAlertController.class] || !valid()){Failure(video);return;}
    pending=YES;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:video?@"Начать видеозвонок?":@"Начать аудиозвонок?" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *act){pending=NO;}]];
    __weak UIViewController *weak=p;
    [a addAction:[UIAlertAction actionWithTitle:@"Позвонить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *act){RunAfterDismiss(video,weak,valid,invoke,20);}]];
    [p presentViewController:a animated:YES completion:nil];
}
static BOOL ShouldIntercept(BOOL video){
    if(!atomic_load(&enabled[video?1:0]))return NO;
    if(!NSThread.isMainThread){Quarantine(video);return YES;}
    if(bypassDepth)return NO;
    if(AresCallStatusForVideo(video)!=ARES_READY){Quarantine(video);return YES;}
    return YES;
}
static AresStatus Install(CallRoute *r){
    Method m=NULL;AresStatus s=Check(r,&m);if(s!=ARES_READY)return s;
    if(r->replacement)return ARES_READY;
    IMP original=method_getImplementation(m);SEL sel=method_getName(m);if(!original)return ARES_INIT_FAILED;
    IMP replacement=NULL;
    if(r->mode==2){
        typedef void (*Fn)(id,SEL,id,int64_t,id,BOOL);
        replacement=imp_implementationWithBlock(^void(id target,id invite,int64_t peer,id users,BOOL video){
            if(!ShouldIntercept(video)){((Fn)original)(target,sel,invite,peer,users,video);return;}
            if(!NSThread.isMainThread)return;
            if(!AresCallEnabled(video)){Failure(video);return;}
            UIViewController *p=AresVisiblePresenter();
            if(p!=target && p!=invite){Failure(video);return;}
            __weak id weakTarget=target,weakInvite=invite;__weak UIViewController *weakP=p;
            Confirm(video,p,^BOOL{UIViewController *v=weakP;return v && AresVisiblePresenter()==v && weakTarget && weakInvite;},
                ^{id t=weakTarget,i=weakInvite;if(t&&i)((Fn)original)(t,sel,i,peer,users,video);});
        });
    }else{
        BOOL video=r->mode==1;typedef void (*Fn)(id,SEL);
        replacement=imp_implementationWithBlock(^void(UINavigationItem *item){
            if(!ShouldIntercept(video)){((Fn)original)(item,sel);return;}
            if(!NSThread.isMainThread)return;
            if(!AresCallEnabled(video)){Failure(video);return;}
            UIViewController *p=AresVisiblePresenter();__weak UINavigationItem *weakItem=item;__weak UIViewController *weakP=p;
            Confirm(video,p,^BOOL{UIViewController *v=weakP;return v && AresVisiblePresenter()==v && IsItemPresenter(v,weakItem);},
                ^{UINavigationItem *i=weakItem;if(i)((Fn)original)(i,sel);});
        });
    }
    if(!replacement)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);return ARES_QUARANTINED;}
    r->replacement=replacement;return ARES_READY;
}
AresState AresRequestCall(BOOL video,BOOL enable){
    int f=video?1:0;
    if(!enable){atomic_store(&enabled[f],false);return AresRequest(AresCallStatusForVideo(video),false);}
    AresStatus s=AresCallStatusForVideo(video);if(s!=ARES_READY)return AresRequest(s,true);
    for(NSUInteger i=0;i<routeCount;i++)if(routes[i].mode==f || routes[i].mode==2){
        s=Install(&routes[i]);if(s!=ARES_READY){Quarantine(video);return AresRequest(s,true);}
    }
    atomic_store(&enabled[f],true);return AresRequest(ARES_READY,true);
}
