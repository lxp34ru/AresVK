#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresMethodPolicy.h"
#import "AresRuntime.h"
#import "AresScreenshotPolicy.h"
#include <dlfcn.h>
#include <stdatomic.h>
#include <string.h>

// The supplied 1.0.4 (29) client implements MessengerNetworkClientExternal here.
// Neither UIKit screenshot notifications nor ViewScreenshotProtector is changed.
enum { Perform,Process,RequestMethod,Parameters,Cancel,Cancelled,Handler,ProcessingQueue,ErrorResult,QueueMain,QueueDispatch,CancelBlock,Count };
static NSString *const names[]={@"VKClient",@"VKClient",@"VKAPIRequest",@"KITHTTPRequest",@"KITHTTPRequest",@"KITHTTPRequest",@"VKAPIRequest",@"VKAPIRequest",@"VKAPIRequestResult",@"KITQueue",@"KITQueue",@"KITHTTPRequest"};
static NSString *const selectors[]={
    @"performWithMethod:parameters:headers:topPriority:processingQueue:response:failure:",@"process:",
    @"method",@"parameters",@"cancel",@"cancelled",@"handler",@"processingQueue",@"resultWithError:request:",@"main",@"dispatch:",@"cancelBlock"
};
static NSString *const abis[]={@"@68@0:8@16@24@32B40@44@?52@?60",@"@24@0:8@16",@"@16@0:8",@"@16@0:8",@"v16@0:8",@"B16@0:8",@"@?16@0:8",@"@16@0:8",@"@32@0:8@16@24",@"@16@0:8",@"v24@0:8@?16",@"@?16@0:8"};
_Static_assert(sizeof(names)/sizeof(names[0])==Count,"Screenshot method names must match the probe count");
_Static_assert(sizeof(selectors)/sizeof(selectors[0])==Count,"Screenshot selectors must match the probe count");
_Static_assert(sizeof(abis)/sizeof(abis[0])==Count,"Screenshot ABIs must match the probe count");
static Method nativeMethods[Count];
static IMP original[Count],replacement[2];
static Class clientClass,requestClass,resultClass,queueClass;
static atomic_bool enabled,quarantined;

static BOOL ClassImage(NSString *name,NSString *image,NSString *uuid){
    return AresVerifiedClassImage(objc_lookUpClass(name.UTF8String),image,uuid);
}
static BOOL NativeMethodImage(IMP implementation,Class owner){
    Dl_info image={0};const char *path=class_getImageName(owner);
    return path && dladdr((const void *)implementation,&image) &&
        image.dli_fname && !strcmp(path,image.dli_fname);
}
static BOOL Current(void){
    for(unsigned i=0;i<Count;i++){
        IMP expected=i<2?replacement[i]:original[i];
        if(!nativeMethods[i] || !expected || method_getImplementation(nativeMethods[i])!=expected)return NO;
    }
    return YES;
}
static void Quarantine(void){atomic_store(&enabled,false);atomic_store(&quarantined,true);}

AresStatus AresScreenshotPrivacyStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    if(atomic_load(&quarantined))return ARES_QUARANTINED;
    for(NSString *name in @[@"VKClient",@"VKAPIRequest",@"VKAPIRequestResult"])
        if(!ClassImage(name,@"DMJOcean.framework/DMJOcean",@"032dd954d4443b5fb26bdacf29c20ecb"))return ARES_HOST_CHANGED;
    if(!ClassImage(@"KITHTTPRequest",@"UZSpruceOak.framework/UZSpruceOak",@"6c394ae505f034708f21023b44d2e436") ||
       !ClassImage(@"KITQueue",@"FFOrbit.framework/FFOrbit",@"e9473b6d37ad3861bb9ba33f309b87c6"))return ARES_HOST_CHANGED;
    if(!AresVerifiedFrameworkImage(@"GWFalconCobalt.framework/GWFalconCobalt",@"393216bd3c2333ec822d4d7cc4f662ca"))return ARES_HOST_CHANGED;
    Class base=objc_lookUpClass("KITHTTPRequest");
    if(class_getSuperclass(objc_lookUpClass("VKAPIRequest"))!=base)return ARES_ABI_CHANGED;
    for(unsigned i=0;i<Count;i++){
        Class cls=objc_lookUpClass(names[i].UTF8String);BOOL meta=i==ErrorResult || i==QueueMain;
        if(meta)cls=object_getClass(cls);
        Method method=NULL;
        AresStatus status=AresFindOwnMethod(cls,NSSelectorFromString(selectors[i]),abis[i].UTF8String,
                                            meta?object_getClass(NSObject.class):NSObject.class,&method);
        if(status!=ARES_READY)return status;
        // A matching class UUID/ABI cannot make a pre-existing foreign IMP into
        // the native factory/handler contract inspected in the supplied image.
        if(!nativeMethods[i] && !NativeMethodImage(method_getImplementation(method),objc_lookUpClass(names[i].UTF8String)))return ARES_QUARANTINED;
        if(nativeMethods[i] && (nativeMethods[i]!=method ||
           method_getImplementation(method)!=(i<2?replacement[i]:original[i])))return ARES_QUARANTINED;
    }
    return ARES_READY;
}
BOOL AresScreenshotPrivacyEnabled(void){return atomic_load(&enabled) && AresScreenshotPrivacyStatus()==ARES_READY;}

static id Get(id object,unsigned index){
    return ((id(*)(id,SEL))original[index])(object,method_getName(nativeMethods[index]));
}
static BOOL CancelOutgoingScreenshot(id client,id request){
    if(!AresScreenshotScopeActive(client) ||
       (!atomic_load(&enabled) && !AresScreenshotRequestHandled(client,request)))return NO;
    if(!Current()){Quarantine();return NO;}
    if(object_getClass(client)!=clientClass || object_getClass(request)!=requestClass)return NO;
    id method=Get(request,RequestMethod),parameters=Get(request,Parameters);
    if(!AresScreenshotScopeMatches(client,method,parameters))return NO;
    // Reentrant submission is already completed, but a reused object with a
    // different payload must still reach the original process method.
    if(AresScreenshotRequestHandled(client,request))return YES;
    if(!atomic_load(&enabled))return NO;
    if(((BOOL(*)(id,SEL))original[Cancelled])(request,method_getName(nativeMethods[Cancelled])))return NO;
    // At this factory boundary there is no native transport cancellation block.
    // A preinstalled block could complete the request itself; decline it rather
    // than deliver the same callback a second time.
    if(Get(request,CancelBlock)){Quarantine();return NO;}
    // VKClient's factory installs void (^)(VKAPIRequestResult *). Deliver its
    // native cancellation result on its queue; never invent success or invoke
    // the SDK's opaque response/failure blocks directly.
    void (^handler)(id)=Get(request,Handler);
    id queue=Get(request,ProcessingQueue);
    if(!queue)queue=Get(queueClass,QueueMain);
    if(!handler || object_getClass(queue)!=queueClass){Quarantine();return NO;}
    NSError *error=[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorCancelled userInfo:nil];
    id result=((id(*)(id,SEL,id,id))original[ErrorResult])(resultClass,method_getName(nativeMethods[ErrorResult]),error,request);
    if(object_getClass(result)!=resultClass || !Current()){Quarantine();return NO;}
    if(!atomic_load(&enabled))return NO;
    return AresCancelScopedScreenshot(client,request,method,parameters,result,^{
        ((void(*)(id,SEL))original[Cancel])(request,method_getName(nativeMethods[Cancel]));
    },^(dispatch_block_t completion){
        ((void(*)(id,SEL,id))original[QueueDispatch])(queue,method_getName(nativeMethods[QueueDispatch]),completion);
    },handler);
}
AresState AresRequestScreenshotPrivacy(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){atomic_store(&enabled,false);return AresRequest(AresScreenshotPrivacyStatus(),false);}
    AresStatus status=AresScreenshotPrivacyStatus();if(status!=ARES_READY)return AresRequest(status,true);
    if(!replacement[Perform]){
        for(unsigned i=0;i<Count;i++){
            Class cls=objc_lookUpClass(names[i].UTF8String);
            nativeMethods[i]=(i==ErrorResult || i==QueueMain)?class_getClassMethod(cls,NSSelectorFromString(selectors[i])):class_getInstanceMethod(cls,NSSelectorFromString(selectors[i]));
            original[i]=method_getImplementation(nativeMethods[i]);
            if(!NativeMethodImage(original[i],cls)){Quarantine();return AresRequest(ARES_QUARANTINED,true);}
        }
        clientClass=objc_lookUpClass("VKClient");requestClass=objc_lookUpClass("VKAPIRequest");
        resultClass=objc_lookUpClass("VKAPIRequestResult");queueClass=objc_lookUpClass("KITQueue");
        SEL perform=method_getName(nativeMethods[Perform]),process=method_getName(nativeMethods[Process]);
        IMP performHook=imp_implementationWithBlock(^id(id client,id method,id parameters,id headers,BOOL priority,id queue,id response,id failure){
            id (^forward)(void)=^id{
                return ((id(*)(id,SEL,id,id,id,BOOL,id,id,id))original[Perform])(client,perform,method,parameters,headers,priority,queue,response,failure);
            };
            if(!atomic_load(&enabled) && !AresScreenshotScopeActive(client))return forward();
            NSDictionary *identity=nil;
            if(atomic_load(&enabled)){
                if(!Current())Quarantine();
                else if(object_getClass(client)==clientClass)identity=AresScreenshotIdentity(method,parameters);
            }
            return AresWithScreenshotScope(client,identity,forward);
        });
        IMP processHook=imp_implementationWithBlock(^id(id client,id request){
            if(CancelOutgoingScreenshot(client,request))return request;
            return ((id(*)(id,SEL,id))original[Process])(client,process,request);
        });
        if(!performHook || !processHook){
            if(performHook)imp_removeBlock(performHook);if(processHook)imp_removeBlock(processHook);
            Quarantine();return AresRequest(ARES_INIT_FAILED,true);
        }
        // Disabled until both hooks are installed and all captured IMPs match.
        replacement[Perform]=performHook;replacement[Process]=processHook;
        if(!AresInstallIMP(nativeMethods[Process],original[Process],processHook) ||
           !AresInstallIMP(nativeMethods[Perform],original[Perform],performHook) || !Current()){
            Quarantine();return AresRequest(ARES_QUARANTINED,true);
        }
    }
    atomic_store(&enabled,true);return AresRequest(ARES_READY,true);
}
