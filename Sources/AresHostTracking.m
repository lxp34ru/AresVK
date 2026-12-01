#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import <objc/runtime.h>
#include <stdatomic.h>
#include <string.h>

// Scope is deliberately limited to the native post text UI analytics tracker.
// Do not intercept requests, network transport, account/security events or media telemetry.
static NSString *const Tracker=@"_TtC14SNPrairieBrook24PostTextAnalyticsTracker";
typedef struct { __unsafe_unretained NSString *selector; IMP hook; Method method; } Route;
static Route routes[]={
    {@"didSelectText",NULL,NULL},
    {@"didSelectAllText",NULL,NULL},
    {@"didCopyText",NULL,NULL}
};
static const NSUInteger count=sizeof(routes)/sizeof(routes[0]);
static atomic_bool enabled,quarantine;
static AresStatus Check(Route *r,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(Tracker,r->selector,@"v16@0:8",NSObject.class,&m);
    if(s!=ARES_READY)return s;
    Class cls=objc_lookUpClass(Tracker.UTF8String);
    const char *path=cls?class_getImageName(cls):NULL;
    NSString *image=path?[NSString stringWithUTF8String:path]:nil;
    if(!image || ![image.stringByResolvingSymlinksInPath isEqualToString:NSBundle.mainBundle.executablePath.stringByResolvingSymlinksInPath])return ARES_HOST_CHANGED;
    if(r->hook && (r->method!=m || method_getImplementation(m)!=r->hook))return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
AresStatus AresTrackingStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(atomic_load(&quarantine))return ARES_QUARANTINED;
    for(NSUInteger i=0;i<count;i++){
        AresStatus s=Check(&routes[i],NULL);if(s!=ARES_READY)return s;
    }
    return ARES_READY;
}
BOOL AresTrackingEnabled(void){return atomic_load(&enabled) && AresTrackingStatus()==ARES_READY;}
static AresStatus Install(Route *r){
    Method m=NULL;AresStatus s=Check(r,&m);if(s!=ARES_READY)return s;
    if(r->hook)return ARES_READY;
    IMP original=method_getImplementation(m);SEL cmd=method_getName(m);
    Class exact=objc_lookUpClass(Tracker.UTF8String);
    if(!original || !exact)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(id tracker){
        if(AresSuppressPostTextTelemetry(atomic_load(&enabled),object_getClass(tracker)==exact,sel_getName(cmd)))return;
        ((void(*)(id,SEL))original)(tracker,cmd);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,hook)){imp_removeBlock(hook);return ARES_QUARANTINED;}
    r->method=m;r->hook=hook;return ARES_READY;
}
AresState AresRequestTracking(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){atomic_store(&enabled,false);return AresRequest(AresTrackingStatus(),false);}
    AresStatus s=AresTrackingStatus();if(s!=ARES_READY)return AresRequest(s,true);
    for(NSUInteger i=0;i<count;i++){
        s=Install(&routes[i]);
        if(s!=ARES_READY){atomic_store(&enabled,false);atomic_store(&quarantine,true);return AresRequest(s,true);}
    }
    atomic_store(&enabled,true);return AresRequest(ARES_READY,true);
}
