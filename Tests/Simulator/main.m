#import <UIKit/UIKit.h>
#import "AresCore.h"
#import "AresRuntime.h"
#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresCategories.h"
#import "AresPreferences.h"
#import "AresTextPolicy.h"
#import "AresGraffitiImage.h"
#import "AresHostBrand.h"
#import "AresLocalImage.h"
#import "AresTranslationBridge.h"
#import "AresFeedPolicy.h"
#import "AresVisibilityPolicy.h"
#import "AresVideoPhotosExport.h"
#import "AresDirectAudioDownload.h"
#import "AresViewPairLease.h"
#import "AresHiddenViewLease.h"
#import "AresBarItemLease.h"
#import "TestHost.h"
#import "FixturePhase.h"
#import "PhotosFixture.h"
#include <assert.h>
#include <dlfcn.h>

void TestRuntimePolicy(void);
void TestVideoPolicy(void);
NSDictionary *RunFixtureFiles(UIViewController *presenter);
UIViewController *AresMakeRegressionRoot(void);
NSDictionary *RunAccountlessFixture(UIViewController *parent,NSString *launchID);
// Deliberately similar class name inside a DIFFERENT bundle. The production guard
// must reject it even with an otherwise matching method signature.
@interface VKMMainController:UIViewController
- (BOOL)isTabBarRedesignEnabled;
@end
@implementation VKMMainController
- (BOOL)isTabBarRedesignEnabled{return NO;}
@end

// Test the actual shared installation primitive in the dynamically linked dylib.
// This class belongs to the test app; no production host guard is altered.
@interface AresHookFixture:NSObject
@property(nonatomic) NSUInteger calls;
- (void)fixtureEvent;
@end
@implementation AresHookFixture
- (void)fixtureEvent{self.calls++;}
@end
@interface AresHookFixtureChild:AresHookFixture
@end
@implementation AresHookFixtureChild
@end
static void RunHookLifecycle(void){
    Method method=class_getInstanceMethod(AresHookFixture.class,@selector(fixtureEvent));
    IMP original=method_getImplementation(method);
    SEL selector=method_getName(method);
    __block BOOL enabled=NO;
    IMP replacement=imp_implementationWithBlock(^void(AresHookFixture *fixture){
        if(AresSuppressPostTextTelemetry(enabled,object_getClass(fixture)==AresHookFixture.class,"didCopyText"))return;
        ((void(*)(id,SEL))original)(fixture,selector);
    });
    assert(replacement);
    assert(!AresInstallIMP(method,replacement,original));
    assert(method_getImplementation(method)==original);
    assert(AresInstallIMP(method,original,replacement));
    AresHookFixture *a=[AresHookFixture new];AresHookFixtureChild *b=[AresHookFixtureChild new];
    for(NSUInteger i=0;i<1000;i++){
        enabled=(i%2==0);[a fixtureEvent];[b fixtureEvent];
    }
    assert(a.calls==500 && b.calls==1000);
    assert(!AresInstallIMP(method,original,replacement));
    assert(method_getImplementation(method)==replacement);
    assert(method_setImplementation(method,original)==replacement);
    assert(imp_removeBlock(replacement));
    [a fixtureEvent];assert(a.calls==501);
}
static void RequireInactive(AresState s){assert(!s.enabled && s.status!=ARES_READY);}
static void VerifyFixtureLibrary(void){
    Dl_info image={0};
    assert(dladdr((const void *)&AresVerifiedHost,&image) && image.dli_fname);
    assert([[[NSString stringWithUTF8String:image.dli_fname] lastPathComponent] isEqualToString:@"AresVK.dylib"]);
    assert(!AresVerifiedHost());
}
static void RunGuards(void){
    VerifyFixtureLibrary();
    // A matching test UI may not start a production video Photos transaction.
    __block BOOL invoked=NO;
    assert(!AresStartAuthorizedVideoPhotosExport([UIViewController new],[NSURL fileURLWithPath:@"/fixture.mp4"],^BOOL{invoked=YES;return YES;},^(BOOL saved,NSString *error){invoked=YES;}));
    assert(!invoked);
    assert(!AresStartAuthorizedVideoDownload([UIViewController new],[NSURL URLWithString:@"https://example.test/fixture.mp4"],^BOOL{invoked=YES;return YES;},^(BOOL saved,NSString *error){invoked=YES;}));
    assert(!invoked);
    AresCancelAuthorizedVideoPhotosExport();
    for(unsigned k=0;k<3;k++){
        assert(!AresStartAuthorizedAudioDownload([UIViewController new],[NSURL URLWithString:@"https://example.test/fixture.m4a"],@"fixture",(AresAudioKind)k,^BOOL{invoked=YES;return YES;}));
        assert(!invoked);
    }
    Method before=class_getInstanceMethod(VKMMainController.class,@selector(isTabBarRedesignEnabled));
    IMP original=method_getImplementation(before);Method out=NULL;
    assert(AresOwnMethod(@"VKMMainController",@"isTabBarRedesignEnabled",[NSString stringWithUTF8String:method_getTypeEncoding(before)],UIViewController.class,&out)==ARES_HOST_CHANGED);
    assert(out==NULL);
    RequireInactive(AresRequestHostExtras(@"RedesignedTabs",YES));
    RequireInactive(AresRequestHostExtras(@"FeedCopy",YES));AresSetFeedContextActions(YES);AresSetFeedContextActions(NO);
    RequireInactive(AresRequestHostExtras(@"FeedPostAsImage",YES));
    RequireInactive(AresRequestHostExtras(@"FeedTranslate",YES));
    assert(AresChatTranslationStatus()==ARES_HOST_CHANGED);
    assert(AresInstallChatTranslation()==ARES_HOST_CHANGED);
    RequireInactive(AresRequestHostExtras(@"DisableMarusya",YES));
    RequireInactive(AresRequestWidgets(YES));
    RequireInactive(AresRequestTracking(YES));RequireInactive(AresRequestGraffiti(YES));RequireInactive(AresRequestPhotoExport(YES));RequireInactive(AresRequestStoryExport(YES));
    RequireInactive(AresRequestPollResults(YES));RequireInactive(AresRequestNativeVideoProgress(YES));RequireInactive(AresRequestSendGraffiti(YES));
    for(NSString *key in @[@"VideoDownload",@"ClipsDownload"]){
        assert(AresHostVideoExportFeature(key));
        assert(AresHostVideoExportStatus(key)==ARES_HOST_CHANGED);
        RequireInactive(AresRequestHostVideoExport(key,YES));
        assert(!AresHostVideoExportEnabled(key));
    }
    assert(!AresHostVideoExportFeature(@"DownloadVideo"));
    AresResetHostVideoExport();
    assert(!AresVerifiedFrameworkImage(@"GWFalconCobalt.framework/GWFalconCobalt",@"393216bd3c2333ec822d4d7cc4f662ca"));
    assert(AresVoiceDownloadStatus()==ARES_HOST_CHANGED);
    RequireInactive(AresRequestVoiceDownload(YES));
    assert(!AresVoiceDownloadEnabled());
    AresRequestVoiceDownload(NO);
    assert(AresHostBrandStatus()==ARES_HOST_CHANGED);
    AresRestoreHostBrand();
    RequireInactive(AresRequestCall(NO,YES));RequireInactive(AresRequestCall(YES,YES));
    RequireInactive(AresRequestCallButton(NO,YES));RequireInactive(AresRequestCallButton(YES,YES));
    RequireInactive(AresRequestVisibility(@"HideChatBanner",YES));
    RequireInactive(AresRequestVisibility(@"NoDiscoverStories",YES));
    RequireInactive(AresRequestPlayerGesture(YES));
    RequireInactive(AresRequestStoryVisibility(@"FeedNoStoryBanner",YES));
    RequireInactive(AresRequestStoryVisibility(@"NoCreateStory",YES));
    RequireInactive(AresRequestMusicDownload(YES));RequireInactive(AresRequestMusicButton(YES));
    RequireInactive(AresRequestHostLinks(@"AddCbAction",YES));
    RequireInactive(AresRequestHostLinks(@"SafariRedirect",YES));
    RequireInactive(AresRequestHostLinks(@"AutoCheckCb",YES));
    RequireInactive(AresRequestHostControls(@"NoTyping",YES));
    RequireInactive(AresRequestHostControls(@"DisableSwipeToCam",YES));
    RequireInactive(AresRequestHostControls(@"HidePeerBanner",YES));
    RequireInactive(AresRequestScreenshotPrivacy(YES));
    RequireInactive(AresRequestBackgroundSupport(YES));RequireInactive(AresRequestAutoCache(YES));
    assert(!AresClearHostResponseCache(nil));
    for(NSString *key in [AresVisibilityKeys(YES) arrayByAddingObjectsFromArray:AresVisibilityKeys(NO)])
        RequireInactive(AresRequestHostLists(key,YES));
    for(NSString *key in @[@"FeedNoFriends",@"FeedNoMiniApps",@"FeedNoClips",@"FeedNoVKVids",@"NoAds",@"FeedNoCreators"])
        RequireInactive(AresRequestHostFeed(key,YES));
    for(NSString *key in @[@"ProfilePic",@"ProfileInfo",@"ShowPlatform"])
        RequireInactive(AresRequestHostProfile(key,YES));
    assert(AresHostTabStatus(@"ActiveTabs")!=ARES_READY);AresInstallSharedTabContext();
    assert(AresHostTabStatus(@"StartupTab")!=ARES_READY);assert(AresHostTabStatus(@"MsgBadge")!=ARES_READY);
    AresRestoreHostTabsIfReady();
    assert(AresSettingsEntryStatus()!=ARES_READY);
    assert(method_getImplementation(before)==original);
    assert(![[VKMMainController new] isTabBarRedesignEnabled]);
    AresResetHostFeatures();
    assert(method_getImplementation(before)==original);
}
static void RunUIKit(UIViewController *controller){
    assert(controller.viewIfLoaded.window);
    assert(AresVisiblePresenter()==controller);
    assert(AresCategories().count==5);
    UIViewController *translation=AresMakeTranslationController(@"Hello, world!");
    assert(translation && translation.modalPresentationStyle==UIModalPresentationPageSheet);
    assert(!AresMakeTranslationController(@" "));
    assert(!AresMakeTranslationController([@"" stringByPaddingToLength:12001 withString:@"x" startingAtIndex:0]));
    assert(AresTranslationLanguageAvailable());
    assert(AresMakeLanguageSettingsController());
    NSUserDefaults *ud=NSUserDefaults.standardUserDefaults;
    NSString *key=@"AresVK.TranslationLanguage.v1";
    AresResetTranslationLanguage();assert(!AresPreferredTranslationLanguage());
    [ud setObject:@"ru" forKey:key];
    assert([AresPreferredTranslationLanguage() isEqualToString:@"ru"]);
    assert(AresMakeTranslationController(@"Hello"));
    [ud setObject:@"zh-Hans" forKey:key];assert([AresPreferredTranslationLanguage() isEqualToString:@"zh-Hans"]);
    for(id bad in @[@42,@"",@"/ru",@"en--US",@"123",@"x",@"a b"]){
        [ud setObject:bad forKey:key];assert(!AresPreferredTranslationLanguage());
    }
    AresResetTranslationLanguage();assert(![ud objectForKey:key]);
    UIGraphicsImageRendererFormat *gf=[UIGraphicsImageRendererFormat defaultFormat];
    gf.scale=1;gf.opaque=NO;
    UIImage *large=[[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(2048,1024) format:gf] imageWithActions:^(UIGraphicsImageRendererContext *ctx){
        [UIColor.redColor setFill];UIRectFill(CGRectMake(256,128,1024,512));
    }];
    UIImage *compact=AresCompactGraffitiImage(large);
    assert(compact!=large && CGImageGetWidth(compact.CGImage)==1024 && CGImageGetHeight(compact.CGImage)==512);
    assert(AresCompactGraffitiImage(compact)==compact);
    CGImageAlphaInfo alpha=CGImageGetAlphaInfo(compact.CGImage);
    assert(alpha==kCGImageAlphaPremultipliedFirst || alpha==kCGImageAlphaPremultipliedLast || alpha==kCGImageAlphaFirst || alpha==kCGImageAlphaLast);
    NSURL *directory=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *files=NSFileManager.defaultManager;
    assert([files createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:nil error:nil]);
    NSURL *source=[directory URLByAppendingPathComponent:@"selected.png"];
    NSData *original=UIImagePNGRepresentation(compact);
    assert([original writeToURL:source atomically:YES]);
    NSData *png=AresReadLocalPNG(source,48,24576);
    assert(png.length && png.length<=24576);
    UIImage *icon=[UIImage imageWithData:png];
    assert(icon && CGImageGetWidth(icon.CGImage)==48 && CGImageGetHeight(icon.CGImage)==24);
    assert(!AresReadLocalPNG(source,48,1) && !AresReadLocalPNG(directory,48,24576));
    assert([[NSData dataWithContentsOfURL:source] isEqualToData:original]);
    assert([files removeItemAtURL:directory error:nil]);
    assert(AresVerifiedProgressPercent(0.25,25)==25 && AresVerifiedProgressPercent(0.25,0.25)==25);
    assert(AresVerifiedProgressPercent(1,100)==100 && AresVerifiedProgressPercent(0.99999,99.999)==99);
    assert(AresVerifiedProgressPercent(0.25,75)==NSNotFound && AresVerifiedProgressPercent(-1,15)==NSNotFound);
    // Actual UIKit objects, not a re-signed or simulated copy of the VK client.
    UITextView *text=[[UITextView alloc] initWithFrame:CGRectMake(12,40,300,100)];
    text.editable=NO;text.text=@"Проверка текста";
    [controller.view addSubview:text];
    NSString *snapshot=AresCopyablePostText(text.text,text.editable,YES);
    assert(snapshot.length && AresPostTextStillMatches(snapshot,text.text,text.editable,YES));
    text.text=@"Новый текст";
    assert(!AresPostTextStillMatches(snapshot,text.text,text.editable,YES));
    [text removeFromSuperview];
    UIAction *first=[UIAction actionWithTitle:@"Native" image:nil identifier:@"fixture.native" handler:^(UIAction *action){}];
    UIAction *second=[UIAction actionWithTitle:@"Ares" image:nil identifier:@"fixture.ares" handler:^(UIAction *action){}];
    UIMenu *menu=[UIMenu menuWithTitle:@"" children:@[first]];
    UIMenu *extended=[menu menuByReplacingChildren:[menu.children arrayByAddingObject:second]];
    assert(menu.children.count==1 && extended.children.count==2);
    assert([extended.children[0] isKindOfClass:UIAction.class]);
    assert([((UIAction *)extended.children[0]).identifier isEqualToString:first.identifier]);
    assert(AresMayHideSearchTab(4,1,2,true,false));
    assert(!AresMayHideSearchTab(4,1,1,true,false));
    assert(AresFeedCanFilter(4,1,true));assert(!AresFeedCanFilter(4,4,true));
}

@interface AresSettingsSurfaceFixture : UIViewController <UITableViewDataSource,UITableViewDelegate>
@end
@implementation AresSettingsSurfaceFixture
- (void)loadView {
    UITableView *table=[[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    table.dataSource=self;
    table.delegate=self;
    self.view=table;
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {return 1;}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.textLabel.text=@"Штатная настройка";
    return cell;
}
@end

static void RunSettingsEntry(UIViewController *root){
    UIWindow *window=root.viewIfLoaded.window;
    assert(window);
    AresSettingsSurfaceFixture *settings=[AresSettingsSurfaceFixture new];
    __weak UIViewController *expected=settings;
    __block NSUInteger opens=0;
    void (^open)(UIViewController *)=^(UIViewController *presenter){
        assert(presenter==expected);
        opens++;
    };
    assert(!AresVerifiedHost() && !AresAttachSettingsEntry(settings,open));
    UIBarButtonItem *native=[[UIBarButtonItem alloc] initWithTitle:@"Штатная кнопка" style:UIBarButtonItemStylePlain target:nil action:NULL];
    settings.navigationItem.rightBarButtonItems=@[native];
    // Keep the shared fixture root in its window during these UIKit transitions.
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:settings];
    [root addChildViewController:nav];
    nav.view.frame=root.view.bounds;
    nav.view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    [root.view addSubview:nav.view];
    [nav didMoveToParentViewController:root];
    [nav setNavigationBarHidden:YES animated:NO];
    UITableView *table=(UITableView *)settings.view;
    UIView *header=[[UIView alloc] initWithFrame:CGRectMake(0,0,100,44)];
    table.tableHeaderView=header;
    [nav.view layoutIfNeeded];
    assert(AresAttachSettingsEntry(settings,open));
    UIButton *button=(UIButton *)table.tableFooterView;
    assert([button isKindOfClass:UIButton.class] && [[button titleForState:UIControlStateNormal] isEqualToString:@"AresVK"]);
    assert(AresAttachSettingsEntry(settings,open) && table.tableFooterView==button);
    [table layoutIfNeeded];
    [button sendActionsForControlEvents:UIControlEventTouchUpInside];
    assert(opens==1 && table.tableHeaderView==header && table.dataSource==settings && table.delegate==settings);
    assert([settings.navigationItem.rightBarButtonItems isEqualToArray:@[native]]);

    UIView *footer=[[UIView alloc] initWithFrame:CGRectMake(0,0,100,44)];
    table.tableFooterView=footer;
    table.tableHeaderView=nil;
    assert(AresAttachSettingsEntry(settings,open) && table.tableHeaderView==button && table.tableFooterView==footer);
    [table layoutIfNeeded];
    [button sendActionsForControlEvents:UIControlEventTouchUpInside];
    assert(opens==2);
    table.tableHeaderView=header;
    assert(!AresAttachSettingsEntry(settings,open) && table.tableFooterView==footer);
    [nav setNavigationBarHidden:NO animated:NO];
    assert(AresAttachSettingsEntry(settings,open));
    NSArray<UIBarButtonItem *> *items=settings.navigationItem.rightBarButtonItems;
    UIBarButtonItem *barItem=items.lastObject;
    assert(items.count==2 && items.firstObject==native && [barItem.title isEqualToString:@"AresVK"]);
    assert(AresAttachSettingsEntry(settings,open) && [settings.navigationItem.rightBarButtonItems isEqualToArray:items]);
    [button sendActionsForControlEvents:UIControlEventTouchUpInside];
    assert(opens==2);
    assert([UIApplication.sharedApplication sendAction:barItem.action to:barItem.target from:barItem forEvent:nil]);
    assert(opens==3 && table.tableFooterView==footer);

    table.tableFooterView=nil;
    assert(AresAttachSettingsEntry(settings,open) && table.tableFooterView==button);
    assert([settings.navigationItem.rightBarButtonItems isEqualToArray:@[native]]);
    [nav willMoveToParentViewController:nil];
    [nav.view removeFromSuperview];
    [nav removeFromParentViewController];
    assert(root.viewIfLoaded.window==window && root.navigationController.topViewController==root);
    [button sendActionsForControlEvents:UIControlEventTouchUpInside];
    assert(opens==3);
    assert(AresSettingsEntryStatus()==ARES_HOST_CHANGED);
}

static UITableViewCell *SettingsCell(UITableViewController *panel,NSString *title){
    UITableView *table=panel.tableView;
    id<UITableViewDataSource> source=table.dataSource;
    for(NSInteger section=0;section<[source numberOfSectionsInTableView:table];section++){
        for(NSInteger row=0;row<[source tableView:table numberOfRowsInSection:section];row++){
            NSIndexPath *index=[NSIndexPath indexPathForRow:row inSection:section];
            UITableViewCell *cell=[source tableView:table cellForRowAtIndexPath:index];
            if([cell.textLabel.text isEqualToString:title])return cell;
        }
    }
    return nil;
}

static void RunSettingsRows(void){
    Class panelClass=NSClassFromString(@"AresPanel");
    assert([panelClass isSubclassOfClass:UITableViewController.class]);
    UITableViewController *panel=[(UITableViewController *)[panelClass alloc] initWithStyle:UITableViewStyleInsetGrouped];
    NSString *suite=[@"org.aresvk.fixture.settings." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *defaults=[[NSUserDefaults alloc] initWithSuiteName:suite];
    AresPreferences *preferences=[[AresPreferences alloc] initWithDefaults:defaults];
    [panel setValue:@"Общие" forKey:@"selectedGroup"];
    [panel loadViewIfNeeded];
    [panel setValue:preferences forKey:@"preferences"];
    [panel viewWillAppear:NO];
    UITableViewCell *diagnostics=SettingsCell(panel,@"Диагностика AresVK");
    assert(diagnostics.accessoryType==UITableViewCellAccessoryDisclosureIndicator && !diagnostics.accessoryView);
    UITableViewCell *poll=SettingsCell(panel,@"Показывать ответы в опросах");
    assert([poll.detailTextLabel.text isEqualToString:@(AresReason(ARES_HOST_CHANGED))]);
    assert(!poll.accessoryView && poll.accessoryType==UITableViewCellAccessoryNone);
    UISwitch *filter=(UISwitch *)SettingsCell(panel,@"Показывать недоступные функции").accessoryView;
    assert([filter isKindOfClass:UISwitch.class] && filter.on);
    filter.on=NO;
    [filter sendActionsForControlEvents:UIControlEventValueChanged];
    assert(![preferences.snapshot[@"showUnavailable"] boolValue] && !SettingsCell(panel,@"Показывать ответы в опросах"));
    assert(SettingsCell(panel,@"Диагностика AresVK"));

    [preferences setShowUnavailable:YES];
    [panel setValue:@"Приватность" forKey:@"selectedGroup"];
    [panel viewWillAppear:NO];
    UITableViewCell *screenshot=SettingsCell(panel,@"Не оповещать о скриншоте");
    assert([screenshot.detailTextLabel.text isEqualToString:@(AresReason(ARES_HOST_CHANGED))] && !screenshot.accessoryView);
    [panel setValue:@"Сообщения" forKey:@"selectedGroup"];
    [panel viewWillAppear:NO];
    UITableViewCell *hostOnly=SettingsCell(panel,@"Скрыть кнопку «Аудиозвонок»");
    assert([hostOnly.detailTextLabel.text isEqualToString:@(AresReason(ARES_HOST_CHANGED))] && !hostOnly.accessoryView);
    [defaults removePersistentDomainForName:suite];
}

static void TestViewPairLease(void){
    assert(NSThread.isMainThread);
    UIView *owner=[UIView new],*next=[UIView new],*list=[UIView new],*header=[UIView new];
    [owner addSubview:list];[owner addSubview:header];
    list.userInteractionEnabled=YES;list.accessibilityElementsHidden=NO;
    header.userInteractionEnabled=NO;header.accessibilityElementsHidden=YES;
    AresViewPairLease *lease=[AresViewPairLease acquireForOwner:owner first:list second:header];
    assert(lease && lease.owner==owner && lease.first==list && lease.second==header);
    assert([AresViewPairLease leaseForObject:list]==lease && [AresViewPairLease leaseForObject:header]==lease);
    assert(list.hidden && header.hidden && !list.userInteractionEnabled && !header.userInteractionEnabled);
    assert(list.accessibilityElementsHidden && header.accessibilityElementsHidden);
    assert(![AresViewPairLease acquireForOwner:owner first:list second:header]);
    // UIKit reparenting cannot strand hidden state on the old cell.
    [next addSubview:list];[next addSubview:header];
    assert([AresViewPairLease leaseForObject:list]==lease);
    [lease restore];[lease restore];
    assert(!list.hidden && !header.hidden && list.userInteractionEnabled && !header.userInteractionEnabled);
    assert(!list.accessibilityElementsHidden && header.accessibilityElementsHidden);
    assert(![AresViewPairLease leaseForObject:owner] && ![AresViewPairLease leaseForObject:list]);
    AresViewPairLease *second=[AresViewPairLease acquireForOwner:next first:list second:header];
    assert(second && second!=lease);
    [lease restore];assert(list.hidden && header.hidden);
    // A native change distinguishable from our leased value survives restore.
    header.hidden=NO;header.userInteractionEnabled=YES;header.accessibilityElementsHidden=NO;
    [second restore];
    assert(!list.hidden && !header.hidden && header.userInteractionEnabled && !header.accessibilityElementsHidden);
    // Already-hidden views and foreign ownership are never acquired.
    list.hidden=YES;assert(![AresViewPairLease acquireForOwner:next first:list second:header]);list.hidden=NO;
    assert(![AresViewPairLease acquireForOwner:owner first:list second:header]);
    assert(![AresViewPairLease acquireForOwner:next first:list second:list]);
    // Detached views retain their marker until the explicit restore.
    AresViewPairLease *third=[AresViewPairLease acquireForOwner:next first:list second:header];assert(third);
    [list removeFromSuperview];[header removeFromSuperview];
    [third restore];assert(!list.hidden && !header.hidden);
    assert(![AresViewPairLease leaseForObject:list] && ![AresViewPairLease leaseForObject:header]);
}
static void TestHiddenViewLease(void){
    assert(NSThread.isMainThread);
    UITableViewCell *cell=[UITableViewCell new],*next=[UITableViewCell new];
    UIView *promo=[UIView new],*warning=[UIView new],*nativeHidden=[UIView new];
    [cell.contentView addSubview:promo];[cell.contentView addSubview:warning];[cell.contentView addSubview:nativeHidden];
    nativeHidden.hidden=YES;
    warning.accessibilityElementsHidden=YES;
    assert(![AresHiddenViewLease acquireForOwner:cell view:nativeHidden]);
    assert(![AresHiddenViewLease acquireForOwner:next view:promo]);
    AresHiddenViewLease *a=[AresHiddenViewLease acquireForOwner:cell view:promo];
    AresHiddenViewLease *b=[AresHiddenViewLease acquireForOwner:cell view:warning];
    assert(a && b && a.owner==cell && b.owner==cell);
    assert(promo.hidden && warning.hidden && promo.accessibilityElementsHidden);
    assert(![AresHiddenViewLease acquireForOwner:cell view:promo]);
    [next.contentView addSubview:promo];
    assert([AresHiddenViewLease leaseForView:promo]==a);
    [a restore];[a restore];
    assert(!promo.hidden && !promo.accessibilityElementsHidden && warning.hidden && nativeHidden.hidden);
    assert(![AresHiddenViewLease leaseForView:promo]);
    AresHiddenViewLease *c=[AresHiddenViewLease acquireForOwner:next view:promo];
    assert(c && c!=a);[a restore];assert(promo.hidden);
    // A native visible state change is distinguishable and stays visible.
    promo.hidden=NO;promo.accessibilityElementsHidden=NO;
    [c restore];assert(!promo.hidden && !promo.accessibilityElementsHidden);
    [warning removeFromSuperview];[b restore];
    assert(!warning.hidden && warning.accessibilityElementsHidden);
    assert(nativeHidden.hidden && ![AresHiddenViewLease leaseForView:warning]);
    // The marker survives owner destruction but does not keep the owner alive.
    __weak UIView *weakOwner=nil;AresHiddenViewLease *orphan=nil;UIView *child=[UIView new];
    @autoreleasepool{
        UIView *owner=[UIView new];weakOwner=owner;[owner addSubview:child];
        orphan=[AresHiddenViewLease acquireForOwner:owner view:child];assert(orphan);
    }
    assert(!weakOwner && !orphan.owner && child.hidden);
    [orphan restore];assert(!child.hidden && ![AresHiddenViewLease leaseForView:child]);
}
static void TestBarItemLease(void){
    assert(NSThread.isMainThread);
    UINavigationItem *owner=[UINavigationItem new],*next=[UINavigationItem new];
    NSObject *target=[NSObject new];
    UIBarButtonItem *audio=[[UIBarButtonItem alloc] initWithTitle:@"Audio" style:UIBarButtonItemStylePlain target:target action:@selector(description)];
    UIBarButtonItem *video=[[UIBarButtonItem alloc] initWithTitle:@"Video" style:UIBarButtonItemStylePlain target:target action:@selector(description)];
    UIBarButtonItem *native=[[UIBarButtonItem alloc] initWithTitle:@"Native" style:UIBarButtonItemStylePlain target:target action:@selector(description)];
    UIBarButtonItem *custom=[[UIBarButtonItem alloc] initWithCustomView:[UIView new]];
    owner.rightBarButtonItems=@[audio,video,native,custom];native.hidden=YES;
    assert(![AresBarItemLease acquireForOwner:owner item:native kind:0]);
    assert(![AresBarItemLease acquireForOwner:owner item:custom kind:0]);
    assert(![AresBarItemLease acquireForOwner:next item:audio kind:0]);
    assert(![AresBarItemLease acquireForOwner:owner item:audio kind:2]);
    AresBarItemLease *a=[AresBarItemLease acquireForOwner:owner item:audio kind:0];
    AresBarItemLease *b=[AresBarItemLease acquireForOwner:owner item:video kind:1];
    assert(a && b && a.kind==0 && b.kind==1 && audio.hidden && video.hidden);
    assert([AresBarItemLease leaseForItem:audio]==a);
    assert(![AresBarItemLease acquireForOwner:owner item:audio kind:1]);
    // The target/action changes and the item is moved. Old visibility must
    // not remain just because the item is no longer classified as audio.
    audio.action=@selector(hash);owner.rightBarButtonItems=@[video,native,custom];
    next.leftBarButtonItems=@[audio];
    assert(![AresBarItemLease owner:owner containsItem:audio] && [AresBarItemLease owner:next containsItem:audio]);
    [a restore];[a restore];
    assert(!audio.hidden && video.hidden && native.hidden);
    AresBarItemLease *c=[AresBarItemLease acquireForOwner:next item:audio kind:1];
    assert(c && c!=a);[a restore];assert(audio.hidden);
    [b restore];assert(!video.hidden && audio.hidden && native.hidden);
    audio.hidden=NO;[c restore];
    assert(!audio.hidden && ![AresBarItemLease leaseForItem:audio]);
    // Removal from the navigation item does not invalidate the ownership marker.
    AresBarItemLease *d=[AresBarItemLease acquireForOwner:next item:audio kind:0];assert(d);
    next.leftBarButtonItems=nil;[d restore];assert(!audio.hidden);
}
static void TestMenuReusePolicy(void){
    UITableView *table=[UITableView new];
    UITableViewCell *cell=[UITableViewCell new];
    [table addSubview:cell];cell.textLabel.text=@"Файлы";
    AresHiddenViewLease *lease=[AresHiddenViewLease acquireForOwner:table view:cell];
    assert(lease && cell.hidden);
    assert(AresMenuSelectionMatches(@"RemoveDocs",@[cell.textLabel.text],YES,YES,YES,cell.hidden));
    cell.textLabel.text=@"Поддержка";
    assert(!AresMenuSelectionMatches(@"RemoveDocs",@[cell.textLabel.text],YES,YES,YES,cell.hidden));
    [lease restore];assert(!cell.hidden);
    cell.textLabel.text=@"Файлы";
    assert(!AresMenuSelectionMatches(@"RemoveDocs",@[cell.textLabel.text],YES,NO,YES,cell.hidden));
}
void TestMediaOperationLease(void);
static BOOL FixtureRunsRegression(void){
    NSArray<NSString *> *arguments=NSProcessInfo.processInfo.arguments;
    if([arguments containsObject:@"--ares-interactive"])return NO;
    for(NSString *argument in arguments){
        if([argument hasPrefix:@"--ares-fixture-phase="])return YES;
    }
    return NO;
}
@interface AresFixtureSceneDelegate:UIResponder<UIWindowSceneDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic) BOOL ran,interactive;
@end
@implementation AresFixtureSceneDelegate
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options{
    self.interactive=!FixtureRunsRegression();
    if(self.interactive)VerifyFixtureLibrary();
    else AresFixturePhase(@"scene.connect");
    assert([scene isKindOfClass:UIWindowScene.class]);
    self.window=[[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    UIViewController *root=self.interactive?AresMakeInteractiveTestHost():AresMakeRegressionRoot();root.title=self.interactive?@"AresVK Test Host":@"AresVK isolated test";
    root.view.backgroundColor=UIColor.systemBackgroundColor;
    self.window.rootViewController=[[UINavigationController alloc] initWithRootViewController:root];
    [self.window makeKeyAndVisible];
}
- (void)sceneDidEnterBackground:(UIScene *)scene{
    if(self.interactive)AresInteractiveHostBackground(((UINavigationController *)self.window.rootViewController).topViewController);
}
- (void)sceneDidBecomeActive:(UIScene *)scene{
    if(self.interactive){AresInteractiveHostActive(((UINavigationController *)self.window.rootViewController).topViewController);return;}
    if(self.ran)return;self.ran=YES;
    AresFixturePhase(@"scene.active");
    dispatch_async(dispatch_get_main_queue(),^{
        AresFixturePhase(@"runtime.guards");TestRuntimePolicy();RunGuards();RunHookLifecycle();
        UIViewController *root=((UINavigationController *)self.window.rootViewController).topViewController;
        AresFixturePhase(@"uikit.regression");RunUIKit(root);TestViewPairLease();TestHiddenViewLease();TestBarItemLease();TestMenuReusePolicy();TestMediaOperationLease();
        AresFixturePhase(@"uikit.settings");RunSettingsEntry(root);RunSettingsRows();
        NSString *launchID=NSUUID.UUID.UUIDString;
        AresFixturePhase(@"accountless");NSDictionary *accountless=RunAccountlessFixture(root,launchID);
        AresFixturePhase(@"extended.start");NSDictionary *testHost=RunExtendedTestHost(root,launchID);
        // AVFoundation and staged file tests run off the main UI thread.
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        AresFixturePhase(@"video.policy");TestVideoPolicy();
        AresFixturePhase(@"photos.start");NSDictionary *photos=RunFixturePhotos([accountless[@"phase"] isEqual:@"first"]);
        AresFixturePhase(@"files.start");NSDictionary *files=RunFixtureFiles(root);
        AresFixturePhase(@"report");
        NSMutableDictionary *extended=[accountless mutableCopy];
        extended[@"cases"]=[accountless[@"cases"] arrayByAddingObjectsFromArray:@[@"generated H264 video validation and staging",@"UIKit paired visibility lease reuse and reparenting",@"UIKit single visibility lease and owner lifetime",@"UIKit bar item visibility and changed action",@"UIKit menu reuse and current-label guard",@"shared media reservation and stale release"]];
        NSDictionary *report=@{@"result":@"PASS",@"scope":@"isolated iOS simulator fixture; NOT Hvosty",@"launch_id":launchID,
          @"accountless":extended,@"test_host":testHost,@"photos_fixture":photos,@"files_fixture":files,
          @"tests":@[@"separately built dynamic library loaded by dyld",@"runtime ownership and ABI lookup",@"wrong-host rejection across adapter families",@"UIKit navigation and presentation",@"native settings entry and unavailable panel rows",@"menu preservation",@"visible text reuse guard",@"feed and search invariants",@"actual installation primitive, enable/disable, exact receiver and conflict/restore lifecycle",@"Swift translation hosting controller and invalid-input rejection",@"preferred translation language validation, reset and hosting controller",@"actual bounded UIKit graffiti rendering with alpha",@"bounded selected images and verified native progress values"]};
        NSData *data=[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil];
        NSURL *documents=[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
        assert(data && documents);
        assert([data writeToURL:[documents URLByAppendingPathComponent:@"ares-test-result.json"] options:NSDataWritingAtomic error:nil]);
        });
    });
}
@end
@interface AresFixtureAppDelegate:UIResponder<UIApplicationDelegate>
@end
@implementation AresFixtureAppDelegate
- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)session options:(UISceneConnectionOptions *)options{
    UISceneConfiguration *configuration=[[UISceneConfiguration alloc] initWithName:@"Fixture" sessionRole:session.role];
    configuration.delegateClass=AresFixtureSceneDelegate.class;return configuration;
}
@end
int main(int argc,char **argv){
    @autoreleasepool{
        if(FixtureRunsRegression())AresFixturePhase(@"process.main");
        return UIApplicationMain(argc,argv,nil,NSStringFromClass(AresFixtureAppDelegate.class));
    }
}
