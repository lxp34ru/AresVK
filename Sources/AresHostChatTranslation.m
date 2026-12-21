#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresTextPolicy.h"
#import "AresTranslationBridge.h"
#include <dlfcn.h>
#include <string.h>

static NSString *const Chat=@"ChatController";
static NSString *const Action=@"actionHistoryTranslateMessageWithCmid:peer:text:";
static Method nativeMethod;
static IMP original,installed;
static BOOL quarantined;

static BOOL NativeImage(IMP implementation){
    Dl_info image={0};const char *path=class_getImageName(objc_lookUpClass(Chat.UTF8String));
    return implementation && path && dladdr((const void *)implementation,&image) &&
        image.dli_fname && !strcmp(path,image.dli_fname);
}
AresStatus AresChatTranslationStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantined)return ARES_QUARANTINED;
    Method method=NULL;
    AresStatus status=AresOwnMethod(Chat,Action,@"v40@0:8q16q24@32",UIViewController.class,&method);
    if(status!=ARES_READY)return status;
    if(installed){
        if(method!=nativeMethod || method_getImplementation(method)!=installed)return ARES_QUARANTINED;
    }else if(!NativeImage(method_getImplementation(method)))return ARES_QUARANTINED;
    return AresTranslationAvailable()?ARES_READY:ARES_INIT_FAILED;
}
static UIViewController *Presenter(UIViewController *chat){
    if(object_getClass(chat)!=objc_lookUpClass(Chat.UTF8String) ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
       chat.isBeingDismissed || chat.isMovingFromParentViewController || chat.transitionCoordinator ||
       chat.navigationController.isBeingDismissed)return nil;
    UIWindow *window=chat.viewIfLoaded.window;
    if(!window.isKeyWindow || window.windowScene.activationState!=UISceneActivationStateForegroundActive)return nil;
    UIViewController *presenter=AresVisiblePresenter();
    if(!presenter || presenter.presentedViewController || presenter.isBeingDismissed ||
       presenter.transitionCoordinator || [presenter isKindOfClass:UIAlertController.class] ||
       presenter.viewIfLoaded.window!=window ||
       (presenter!=chat && ![presenter.viewIfLoaded isDescendantOfView:chat.viewIfLoaded]))return nil;
    return presenter;
}
AresStatus AresInstallChatTranslation(void){
    AresStatus status=AresChatTranslationStatus();
    if(status!=ARES_READY || installed)return status;
    nativeMethod=class_getInstanceMethod(objc_lookUpClass(Chat.UTF8String),NSSelectorFromString(Action));
    original=method_getImplementation(nativeMethod);
    if(!NativeImage(original)){quarantined=YES;return ARES_QUARANTINED;}
    SEL selector=method_getName(nativeMethod);
    IMP hook=imp_implementationWithBlock(^void(UIViewController *chat,int64_t cmid,int64_t peer,id text){
        // The text and identity belong to the native user-chosen translation
        // action. Do not query message history or defer a stale chat request.
        if(AresHostExtrasEnabled(@"FeedTranslate") && AresChatTranslationStatus()==ARES_READY){
            UIViewController *presenter=Presenter(chat);
            NSString *source=AresChatTranslationText(text,cmid,peer,presenter!=nil);
            UIViewController *translation=source?AresMakeTranslationController(source):nil;
            if(translation){
                [presenter presentViewController:translation animated:YES completion:nil];
                return;
            }
        }
        ((void(*)(id,SEL,int64_t,int64_t,id))original)(chat,selector,cmid,peer,text);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(nativeMethod,original,hook)){
        imp_removeBlock(hook);quarantined=YES;return ARES_QUARANTINED;
    }
    installed=hook;
    return AresChatTranslationStatus();
}
