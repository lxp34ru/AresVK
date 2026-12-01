#import "AresHostProbe.h"
#import "AresRuntime.h"
#include <stdlib.h>
#include <string.h>
AresStatus AresOwnMethod(NSString *name,NSString *selector,NSString *abi,Class base,Method *out){
    if(out)*out=NULL;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    Class c=objc_lookUpClass(name.UTF8String);
    if(!c)return ARES_CLASS_MISSING;
    if(!base || ![c isSubclassOfClass:base])return ARES_ABI_CHANGED;
    SEL s=NSSelectorFromString(selector);unsigned count=0;Method *list=class_copyMethodList(c,&count),m=NULL;
    for(unsigned i=0;i<count;i++)if(method_getName(list[i])==s){m=list[i];break;}
    free(list);
    if(!m)return ARES_METHOD_MISSING;
    const char *enc=method_getTypeEncoding(m);
    if(!enc || strcmp(enc,abi.UTF8String))return ARES_ABI_CHANGED;
    if(out)*out=m;return ARES_READY;
}
BOOL AresInstallIMP(Method m,IMP original,IMP replacement){
    if(!m || !original || !replacement || method_getImplementation(m)!=original)return NO;
    IMP previous=method_setImplementation(m,replacement);
    if(previous==original)return YES;
    // Do not overwrite another hook on conflict.
    if(method_getImplementation(m)==replacement)method_setImplementation(m,previous);
    return NO;
}
UIViewController *AresVisiblePresenter(void){
    if(!NSThread.isMainThread || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return nil;
    UIWindow *key=nil;
    for(UIScene *scene in UIApplication.sharedApplication.connectedScenes){
        if(![scene isKindOfClass:UIWindowScene.class] || scene.activationState!=UISceneActivationStateForegroundActive)continue;
        for(UIWindow *w in ((UIWindowScene *)scene).windows)if(w.isKeyWindow && w.rootViewController){
            if(key && key!=w)return nil;key=w;
        }
    }
    UIViewController *vc=key.rootViewController;
    for(unsigned i=0;i<32 && vc;i++){
        UIViewController *next=nil;
        if(vc.presentedViewController && !vc.presentedViewController.isBeingDismissed)next=vc.presentedViewController;
        else if([vc isKindOfClass:UINavigationController.class])next=((UINavigationController *)vc).visibleViewController;
        else if([vc isKindOfClass:UITabBarController.class])next=((UITabBarController *)vc).selectedViewController;
        if(!next || next==vc)break;
        vc=next;
    }
    if(!vc.viewIfLoaded.window || vc.isBeingDismissed)return nil;
    return vc;
}
