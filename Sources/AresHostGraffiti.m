#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresGraffitiImage.h"
#import <objc/runtime.h>
#include <stdatomic.h>

static NSString *const Preview=@"VKAPLegoGraffitiPreviewController";
typedef id (*AresGraffitiInitIMP)(id __attribute__((ns_consumed)),SEL,id,id) __attribute__((ns_returns_retained));
static AresGraffitiInitIMP original;
static Class exact;
static atomic_bool enabled,quarantine;
static id CompactInit(id object __attribute__((ns_consumed)),SEL selector,id image,id callback) __attribute__((ns_returns_retained));
static id CompactInit(id object __attribute__((ns_consumed)),SEL selector,id image,id callback){
    if(atomic_load(&enabled) && NSThread.isMainThread && object_getClass(object)==exact &&
       [image isKindOfClass:UIImage.class] && callback)
        image=AresCompactGraffitiImage(image);
    // Keep the original callback object, native initializer semantics and send action.
    return original(object,selector,image,callback);
}
static AresStatus Check(Method *out){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(atomic_load(&quarantine))return ARES_QUARANTINED;
    Method m=NULL;AresStatus s=AresOwnMethod(Preview,@"initWithImage:onSend:",@"@32@0:8@16@?24",UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    Class cls=objc_lookUpClass(Preview.UTF8String);
    const char *path=cls?class_getImageName(cls):NULL;
    NSString *image=path?[NSString stringWithUTF8String:path]:nil;
    if(!image || ![image.stringByResolvingSymlinksInPath isEqualToString:NSBundle.mainBundle.executablePath.stringByResolvingSymlinksInPath])return ARES_HOST_CHANGED;
    if(original && method_getImplementation(m)!=(IMP)CompactInit)return ARES_QUARANTINED;
    if(out)*out=m;
    return ARES_READY;
}
AresStatus AresGraffitiStatus(void){return Check(NULL);}
BOOL AresGraffitiEnabled(void){return atomic_load(&enabled) && Check(NULL)==ARES_READY;}
AresState AresRequestGraffiti(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){atomic_store(&enabled,false);return AresRequest(Check(NULL),false);}
    Method m=NULL;AresStatus s=Check(&m);if(s!=ARES_READY)return AresRequest(s,true);
    if(!original){
        IMP previous=method_getImplementation(m);exact=objc_lookUpClass(Preview.UTF8String);
        if(!previous || !exact)return AresRequest(ARES_INIT_FAILED,true);
        original=(AresGraffitiInitIMP)previous;
        if(!AresInstallIMP(m,previous,(IMP)CompactInit)){
            atomic_store(&quarantine,true);return AresRequest(ARES_QUARANTINED,true);
        }
    }
    atomic_store(&enabled,true);return AresRequest(ARES_READY,true);
}
