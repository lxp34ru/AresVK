#import "AresHost.h"
#import "AresRuntime.h"
#import <objc/runtime.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

static NSString *const SettingsClass=@"_TtC14GEFrostMistral32UserSettingsScreenViewController";
static NSString *const CallClass=@"ChatController";
static NSString *const CallSelector=@"callInviteViewController:didSelectStartCallForPeerId:userIds:video:";
static IMP settingsReplacement, callReplacement;
static AresStatus settingsLast=ARES_UNIMPLEMENTED;
static BOOL audioEnabled,videoEnabled,callQuarantined;
static BOOL confirmationPending;
static char settingsButtonKey,settingsTargetKey;
@interface AresSettingsButtonTarget : NSObject
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,copy) void (^openPanel)(UIViewController *);
- (void)open:(id)sender;
@end
@implementation AresSettingsButtonTarget
- (void)open:(id)sender {
    UIViewController *p=self.presenter;
    if(p && p.viewIfLoaded.window && self.openPanel)self.openPanel(p);
}
@end
typedef void (*SettingsOriginal)(id,SEL,BOOL);
typedef void (*CallOriginal)(id,SEL,id,int64_t,id,BOOL);
static CallOriginal callOriginal;

static Method OwnMethod(Class c,SEL s) {
    if(!c || !s)return NULL;
    unsigned count=0; Method *list=class_copyMethodList(c,&count); Method result=NULL;
    for(unsigned i=0;i<count;i++)if(method_getName(list[i])==s){result=list[i];break;}
    free(list); return result;
}
static AresStatus Probe(NSString *name,NSString *selector,NSString *abi,Method *out) {
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    Class c=objc_lookUpClass(name.UTF8String);
    if(!c)return ARES_CLASS_MISSING;
    if(![c isSubclassOfClass:UIViewController.class])return ARES_ABI_CHANGED;
    Method m=OwnMethod(c,NSSelectorFromString(selector));
    if(!m)return ARES_METHOD_MISSING;
    const char *encoding=method_getTypeEncoding(m);
    if(!encoding || strcmp(encoding,abi.UTF8String))return ARES_ABI_CHANGED;
    if(out)*out=m;
    return ARES_READY;
}
AresStatus AresSettingsEntryStatus(void) {
    Method m=NULL; AresStatus s=Probe(SettingsClass,@"viewDidAppear:",@"v20@0:8B16",&m);
    if(s!=ARES_READY)return s;
    if(!settingsReplacement)return settingsLast;
    return method_getImplementation(m)==settingsReplacement?ARES_READY:ARES_QUARANTINED;
}
AresStatus AresInstallSettingsEntry(void (^openPanel)(UIViewController *)) {
    if(settingsReplacement)return AresSettingsEntryStatus();
    Method m=NULL;
    settingsLast=Probe(SettingsClass,@"viewDidAppear:",@"v20@0:8B16",&m);
    if(settingsLast!=ARES_READY)return settingsLast;
    if(!openPanel){settingsLast=ARES_INIT_FAILED;return settingsLast;}
    SEL sel=NSSelectorFromString(@"viewDidAppear:");
    SettingsOriginal original=(SettingsOriginal)method_getImplementation(m);
    if(!original){settingsLast=ARES_INIT_FAILED;return settingsLast;}
    IMP replacement=imp_implementationWithBlock(^void(UIViewController *vc,BOOL animated){
        original(vc,sel,animated);
        if(!NSThread.isMainThread || !AresVerifiedHost() || !vc.isViewLoaded || !vc.view.window)return;
        UINavigationController *nav=vc.navigationController;
        if(!nav || nav.navigationBarHidden || nav.topViewController!=vc)return;
        UIBarButtonItem *existing=objc_getAssociatedObject(vc,&settingsButtonKey);
        NSArray<UIBarButtonItem *> *items=vc.navigationItem.rightBarButtonItems?:@[];
        if(existing && [items containsObject:existing])return;
        AresSettingsButtonTarget *target=[AresSettingsButtonTarget new];
        target.presenter=vc;target.openPanel=openPanel;
        UIBarButtonItem *button=[[UIBarButtonItem alloc] initWithTitle:@"AresVK" style:UIBarButtonItemStylePlain target:target action:@selector(open:)];
        objc_setAssociatedObject(vc,&settingsTargetKey,target,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(vc,&settingsButtonKey,button,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        vc.navigationItem.rightBarButtonItems=[items arrayByAddingObject:button];
    });
    if(!replacement){settingsLast=ARES_INIT_FAILED;return settingsLast;}
    // Main-thread installation; do not overwrite a method that changed during preparation.
    if(method_getImplementation(m)!=(IMP)original){imp_removeBlock(replacement);settingsLast=ARES_QUARANTINED;return settingsLast;}
    method_setImplementation(m,replacement);settingsReplacement=replacement;return settingsLast;
}
AresStatus AresCallStatus(void) {
    if(callQuarantined)return ARES_QUARANTINED;
    Method m=NULL; AresStatus s=Probe(CallClass,CallSelector,@"v44@0:8@16q24@32B40",&m);
    if(s!=ARES_READY)return s;
    if(callReplacement && method_getImplementation(m)!=callReplacement)return ARES_QUARANTINED;
    return ARES_READY;
}
BOOL AresCallEnabled(BOOL video) {
    return AresCallStatus()==ARES_READY && (video?videoEnabled:audioEnabled);
}
static void QuarantineCall(void){audioEnabled=NO;videoEnabled=NO;callQuarantined=YES;}
static void ConfirmCall(id target,SEL sel,id invite,int64_t peer,id users,BOOL video) {
    if(!callOriginal)return;
    // This adapter deliberately covers only the inspected invitation callback.
    if(!NSThread.isMainThread){callOriginal(target,sel,invite,peer,users,video);return;}
    if(!AresCallEnabled(video)){callOriginal(target,sel,invite,peer,users,video);return;}
    if(confirmationPending)return;
    UIViewController *vc=[invite isKindOfClass:UIViewController.class]?invite:target;
    if(![vc isKindOfClass:UIViewController.class] || !vc.viewIfLoaded.window || vc.presentedViewController || vc.isBeingDismissed){
        QuarantineCall();
        NSLog(@"AresVK: call confirmation disabled; presenter unavailable");
        // Do not place an unexpected call when a requested confirmation could not be shown.
        return;
    }
    confirmationPending=YES;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:video?@"Начать видеозвонок?":@"Начать аудиозвонок?" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *action){confirmationPending=NO;}]];
    __weak UIViewController *weakVC=vc; __weak id weakTarget=target; __weak id weakInvite=invite;
    [a addAction:[UIAlertAction actionWithTitle:@"Позвонить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        confirmationPending=NO;
        id strongTarget=weakTarget,strongInvite=weakInvite; UIViewController *presenter=weakVC;
        if(!strongTarget || !strongInvite || !presenter.viewIfLoaded.window || !AresVerifiedHost() || AresCallStatus()!=ARES_READY){
            QuarantineCall();return;
        }
        callOriginal(strongTarget,sel,strongInvite,peer,users,video);
    }]];
    [vc presentViewController:a animated:YES completion:nil];
}
AresState AresRequestCall(BOOL video,BOOL enable) {
    AresStatus s=AresCallStatus();
    if(!enable){if(video)videoEnabled=NO;else audioEnabled=NO;return AresRequest(s,false);}
    if(s!=ARES_READY)return AresRequest(s,true);
    if(!callReplacement){
        Method m=NULL;s=Probe(CallClass,CallSelector,@"v44@0:8@16q24@32B40",&m);
        if(s!=ARES_READY)return AresRequest(s,true);
        IMP original=method_getImplementation(m);
        if(!original)return AresRequest(ARES_INIT_FAILED,true);
        callOriginal=(CallOriginal)original;
        callReplacement=(IMP)ConfirmCall;
        method_setImplementation(m,callReplacement);
    }
    if(video)videoEnabled=YES;else audioEnabled=YES;
    return AresRequest(ARES_READY,true);
}
