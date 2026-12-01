#import "AresHost.h"
#import "AresRuntime.h"
#import <objc/runtime.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

static NSString *const SettingsClass=@"_TtC14GEFrostMistral32UserSettingsScreenViewController";
static IMP settingsReplacement;
static AresStatus settingsLast=ARES_UNIMPLEMENTED;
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
