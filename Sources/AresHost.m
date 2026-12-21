#import "AresHost.h"
#import "AresRuntime.h"
#import "AresHostProbe.h"

static NSString *const SettingsClass=@"_TtC14GEFrostMistral32UserSettingsScreenViewController";
static NSString *const SettingsListClass=@"_TtC14GEFrostMistral29Component5TableViewController";
static IMP settingsReplacement;
static AresStatus settingsLast=ARES_UNIMPLEMENTED;
static char settingsEntryKey;

@interface AresSettingsEntry : NSObject
@property(nonatomic,weak) UIViewController *presenter;
@property(nonatomic,weak) UITableView *table;
@property(nonatomic,strong) UIButton *tableButton;
@property(nonatomic,strong) UIBarButtonItem *barItem;
@property(nonatomic,copy) void (^openPanel)(UIViewController *);
- (void)open:(id)sender;
@end
@implementation AresSettingsEntry
- (void)open:(id)sender {
    UIViewController *presenter=self.presenter;
    UIWindow *window=presenter.viewIfLoaded.window;
    if(!NSThread.isMainThread || !sender || !window || presenter.presentedViewController || presenter.isBeingDismissed)return;
    if(sender==self.tableButton && self.tableButton.window==window &&
       (self.table.tableFooterView==sender || self.table.tableHeaderView==sender)){
        self.openPanel(presenter);
    }else if(sender==self.barItem){
        UINavigationController *nav=presenter.navigationController;
        if(nav.topViewController==presenter && !nav.navigationBarHidden && !nav.navigationBar.hidden &&
           [presenter.navigationItem.rightBarButtonItems containsObject:self.barItem])self.openPanel(presenter);
    }
}
@end
typedef void (*SettingsOriginal)(id,SEL,BOOL);

static UITableView *SettingsTable(UIViewController *presenter) {
    UIView *root=presenter.viewIfLoaded;
    NSMutableArray<UIView *> *pending=[NSMutableArray arrayWithObject:root];
    UITableView *found=nil;
    for(NSUInteger i=0;i<pending.count && pending.count<=128;i++){
        UIView *view=pending[i];
        if(view.hidden || view.alpha<=0.01)continue;
        if(![view isKindOfClass:UITableView.class]){
            [pending addObjectsFromArray:view.subviews];
            continue;
        }
        UITableView *table=(UITableView *)view;
        if(table.dataSource!=(id)presenter || table.delegate!=(id)presenter || table.window!=root.window)continue;
        if(found)return nil;
        found=table;
    }
    return pending.count<=128?found:nil;
}

BOOL AresAttachSettingsEntry(UIViewController *presenter, void (^openPanel)(UIViewController *)) {
    if(!NSThread.isMainThread || !presenter.viewIfLoaded.window || presenter.isBeingDismissed || !openPanel)return NO;
    AresSettingsEntry *entry=objc_getAssociatedObject(presenter,&settingsEntryKey);
    if(!entry){
        entry=[AresSettingsEntry new];
        entry.presenter=presenter;
        objc_setAssociatedObject(presenter,&settingsEntryKey,entry,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    entry.openPanel=openPanel;
    UITableView *table=SettingsTable(presenter);
    BOOL useFooter=table && (!table.tableFooterView || table.tableFooterView==entry.tableButton);
    BOOL useHeader=table && !useFooter && (!table.tableHeaderView || table.tableHeaderView==entry.tableButton);
    UITableView *previousTable=entry.table;
    if(previousTable && entry.tableButton){
        if((previousTable!=table || !useFooter) && previousTable.tableFooterView==entry.tableButton)previousTable.tableFooterView=nil;
        if((previousTable!=table || !useHeader) && previousTable.tableHeaderView==entry.tableButton)previousTable.tableHeaderView=nil;
    }
    entry.table=(useFooter || useHeader)?table:nil;

    UINavigationItem *item=presenter.navigationItem;
    NSArray<UIBarButtonItem *> *items=item.rightBarButtonItems?:@[];
    UINavigationController *nav=presenter.navigationController;
    BOOL useBar=!entry.table && nav.topViewController==presenter && !nav.navigationBarHidden && !nav.navigationBar.hidden;
    if(entry.barItem && [items containsObject:entry.barItem]){
        if(useBar)return YES;
        NSMutableArray<UIBarButtonItem *> *nativeItems=[items mutableCopy];
        [nativeItems removeObjectIdenticalTo:entry.barItem];
        item.rightBarButtonItems=nativeItems;
    }
    if(entry.table){
        if(!entry.tableButton){
            UIButton *button=[UIButton buttonWithType:UIButtonTypeSystem];
            [button setTitle:@"AresVK" forState:UIControlStateNormal];
            button.accessibilityIdentifier=@"AresVK.settingsEntry";
            button.titleLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
            button.titleLabel.adjustsFontForContentSizeCategory=YES;
            [button addTarget:entry action:@selector(open:) forControlEvents:UIControlEventTouchUpInside];
            entry.tableButton=button;
        }
        UIButton *button=entry.tableButton;
        CGFloat height=MAX(52,button.titleLabel.font.lineHeight+16);
        UIView *installed=useFooter?table.tableFooterView:table.tableHeaderView;
        if(installed!=button || CGRectGetHeight(button.frame)!=height){
            button.frame=CGRectMake(0,0,CGRectGetWidth(table.bounds),height);
            if(useFooter)table.tableFooterView=button;
            else table.tableHeaderView=button;
        }
        return YES;
    }
    if(!useBar)return NO;
    if(!entry.barItem){
        entry.barItem=[[UIBarButtonItem alloc] initWithTitle:@"AresVK" style:UIBarButtonItemStylePlain target:entry action:@selector(open:)];
        entry.barItem.accessibilityIdentifier=@"AresVK.settingsEntry";
    }
    item.rightBarButtonItems=[items arrayByAddingObject:entry.barItem];
    return YES;
}

static AresStatus ProbeSettings(Method *out) {
    AresStatus status=AresOwnMethod(SettingsClass,@"viewDidAppear:",@"v20@0:8B16",UIViewController.class,out);
    if(status!=ARES_READY)return status;
    if(class_getSuperclass(NSClassFromString(SettingsClass))!=NSClassFromString(SettingsListClass))return ARES_HOST_CHANGED;
    return AresOwnMethod(SettingsListClass,@"tableView:cellForRowAtIndexPath:",@"@32@0:8@16@24",UIViewController.class,NULL);
}
AresStatus AresSettingsEntryStatus(void) {
    Method m=NULL; AresStatus s=ProbeSettings(&m);
    if(s!=ARES_READY)return s;
    if(!settingsReplacement)return settingsLast;
    return method_getImplementation(m)==settingsReplacement?ARES_READY:ARES_QUARANTINED;
}
AresStatus AresInstallSettingsEntry(void (^openPanel)(UIViewController *)) {
    if(settingsReplacement)return AresSettingsEntryStatus();
    Method m=NULL;
    settingsLast=ProbeSettings(&m);
    if(settingsLast!=ARES_READY)return settingsLast;
    if(!openPanel){settingsLast=ARES_INIT_FAILED;return settingsLast;}
    SEL sel=NSSelectorFromString(@"viewDidAppear:");
    SettingsOriginal original=(SettingsOriginal)method_getImplementation(m);
    if(!original){settingsLast=ARES_INIT_FAILED;return settingsLast;}
    Class owner=NSClassFromString(SettingsClass);
    void (^openInHost)(UIViewController *)=^(UIViewController *presenter){
        if(AresVerifiedHost() && object_getClass(presenter)==owner)openPanel(presenter);
    };
    IMP replacement=imp_implementationWithBlock(^void(UIViewController *vc,BOOL animated){
        original(vc,sel,animated);
        if(!AresVerifiedHost() || object_getClass(vc)!=owner)return;
        AresAttachSettingsEntry(vc,openInHost);
    });
    if(!replacement){settingsLast=ARES_INIT_FAILED;return settingsLast;}
    // Main-thread installation; do not overwrite a method that changed during preparation.
    if(!AresInstallIMP(m,(IMP)original,replacement)){imp_removeBlock(replacement);settingsLast=ARES_QUARANTINED;return settingsLast;}
    settingsReplacement=replacement;return settingsLast;
}
