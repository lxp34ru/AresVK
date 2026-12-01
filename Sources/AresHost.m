#import "AresHost.h"
#import "AresRuntime.h"
#import "AresHostProbe.h"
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

static AresStatus Probe(NSString *name,NSString *selector,NSString *abi,Method *out) {
    return AresOwnMethod(name,selector,abi,UIViewController.class,out);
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
    if(!AresInstallIMP(m,(IMP)original,replacement)){imp_removeBlock(replacement);settingsLast=ARES_QUARANTINED;return settingsLast;}
    settingsReplacement=replacement;return settingsLast;
}
