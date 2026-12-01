#import <UIKit/UIKit.h>
#import "AresRuntime.h"
#import "AresTabPolicy.h"
#import "AresDirectAudioPolicy.h"
#import "AresPhotoFilePolicy.h"
#import "AresMediaRetryPolicy.h"
#include <assert.h>

void TestPhotoPolicy(void);
void TestAudioExport(void);

// Deliberately test-owned UIKit controllers. No private class impostors,
// account session, network requests, or relaxation of the production guard.
static NSArray<UIViewController *> *MakeTabs(NSArray<NSString *> *ids){
    NSMutableArray *out=[NSMutableArray arrayWithCapacity:ids.count];
    for(NSString *identifier in ids){
        UIViewController *vc=[UIViewController new];
        vc.restorationIdentifier=identifier;
        vc.title=identifier;
        vc.view.backgroundColor=UIColor.systemBackgroundColor;
        vc.tabBarItem=[[UITabBarItem alloc] initWithTitle:identifier image:nil tag:0];
        [out addObject:vc];
    }
    return [out copy];
}
static NSArray<NSString *> *IDs(NSArray<UIViewController *> *controllers){
    return [controllers valueForKey:@"restorationIdentifier"];
}
// This test driver applies the *production policy output* to public UIKit.
// It is not the private VK setItems:animated: adapter.
static BOOL ApplyLayout(UITabBarController *tabs,NSArray<UIViewController *> *source,id layout){
    UIViewController *selected=tabs.selectedViewController;
    NSString *selectedID=selected.restorationIdentifier;
    NSArray *ids=IDs(source);
    NSDictionary *valid=AresTabLayoutForSource(layout,ids,selectedID);
    if(!valid || [source indexOfObjectIdenticalTo:selected]==NSNotFound)return NO;
    NSArray *visible=AresOrderedVisibleTabIDs(ids,valid[@"order"],[NSSet setWithArray:valid[@"hidden"]],selectedID);
    if(!visible)return NO;
    NSMutableArray *next=[NSMutableArray array];
    for(NSString *identifier in visible){
        NSUInteger index=[ids indexOfObject:identifier];
        if(index==NSNotFound)return NO;
        [next addObject:source[index]];
    }
    [tabs setViewControllers:next animated:NO];
    // Selection in this fixture is explicit; it proves no private host behavior.
    tabs.selectedViewController=selected;
    assert([IDs(tabs.viewControllers) isEqual:visible]);
    assert(tabs.selectedViewController==selected);
    return YES;
}
static void TestFixtureTabs(UIViewController *parent,NSDictionary *layout){
    NSArray *ids=@[@"feed",@"messages",@"music",@"profile"];
    NSArray *expected=@[@"profile",@"messages",@"feed"];
    NSArray<UIViewController *> *source=MakeTabs(ids);
    UITabBarController *tabs=[UITabBarController new];
    [parent addChildViewController:tabs];
    tabs.view.frame=parent.view.bounds;
    [parent.view addSubview:tabs.view];
    [tabs didMoveToParentViewController:parent];
    [tabs setViewControllers:source animated:NO];
    tabs.selectedViewController=source[1];
    UIViewController *originalSelection=tabs.selectedViewController;
    assert(originalSelection==source[1]);
    assert(ApplyLayout(tabs,source,layout));
    assert([IDs(tabs.viewControllers) isEqual:expected]);
    NSArray *before=[tabs.viewControllers copy];
    NSDictionary *invalid=@{@"schema":@1,@"order":layout[@"order"],@"hidden":@[@"messages"]};
    assert(!ApplyLayout(tabs,source,invalid));
    assert([tabs.viewControllers isEqualToArray:before] && tabs.selectedViewController==originalSelection);
    NSArray *changed=MakeTabs(@[@"feed",@"messages",@"music",@"other"]);
    assert(!ApplyLayout(tabs,changed,layout));
    assert([tabs.viewControllers isEqualToArray:before] && tabs.selectedViewController==originalSelection);
    // Return the hidden tab at its saved position, then restore native order.
    NSDictionary *shown=@{@"schema":@1,@"order":layout[@"order"],@"hidden":@[]};
    assert(ApplyLayout(tabs,source,shown));
    assert([IDs(tabs.viewControllers) isEqual:layout[@"order"]]);
    NSDictionary *reset=@{@"schema":@1,@"order":ids,@"hidden":@[]};
    assert(ApplyLayout(tabs,source,reset));
    assert([tabs.viewControllers isEqualToArray:source] && tabs.selectedViewController==originalSelection);
    [tabs willMoveToParentViewController:nil];
    [tabs.view removeFromSuperview];[tabs removeFromParentViewController];
}
static void TestSyntheticResponses(void){
    NSURL *audio=[NSURL URLWithString:@"https://example.test/track.wav"];
    NSURL *photo=[NSURL URLWithString:@"https://example.test/photo"];
    for(NSNumber *status in @[@200,@206,@301,@401,@403,@404,@429,@500]){
        NSInteger code=status.integerValue;
        NSHTTPURLResponse *a=[[NSHTTPURLResponse alloc] initWithURL:audio statusCode:code HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"audio/wav",@"Content-Length":@"1024"}];
        NSHTTPURLResponse *p=[[NSHTTPURLResponse alloc] initWithURL:photo statusCode:code HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"image/png",@"Content-Length":@"1024"}];
        assert(AresDirectAudioResponseForSource(a,audio)==(code==200));
        assert(AresPhotoResponseAllowed(p,photo)==(code==200));
    }
    NSError *lost=[NSError errorWithDomain:NSURLErrorDomain code:NSURLErrorNetworkConnectionLost userInfo:nil];
    assert(AresMediaMayRetry(lost,1,YES,NO,NO));
    assert(!AresMediaMayRetry(lost,2,YES,NO,NO));
    assert(!AresMediaMayRetry(lost,1,NO,NO,NO));
    assert(!AresMediaMayRetry(lost,1,YES,YES,NO));
    assert(!AresMediaMayRetry(lost,1,YES,NO,YES));
    for(NSNumber *code in @[@(NSURLErrorCancelled),@(NSURLErrorUserAuthenticationRequired),@(NSURLErrorServerCertificateUntrusted)]){
        NSError *e=[NSError errorWithDomain:NSURLErrorDomain code:code.integerValue userInfo:nil];
        assert(!AresMediaMayRetry(e,1,YES,NO,NO));
    }
}
// The suite and launch marker exist only in this separately linked fixture.
// The first process saves; the second must read those exact values from disk.
NSDictionary *RunAccountlessFixture(UIViewController *parent,NSString *launchID){
    assert(!AresVerifiedHost());
    NSArray *args=NSProcessInfo.processInfo.arguments;
    BOOL first=[args containsObject:@"--ares-fixture-phase=first"];
    BOOL second=[args containsObject:@"--ares-fixture-phase=relaunch"];
    assert(first!=second);
    NSString *suite=@"org.aresvk.fixture.accountless.v1";
    NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:suite];
    assert(ud);
    NSArray *ids=@[@"feed",@"messages",@"music",@"profile"];
    NSArray *order=@[@"profile",@"music",@"messages",@"feed"];
    NSSet *hidden=[NSSet setWithObject:@"music"];
    NSString *markerKey=@"fixture.firstLaunchID";
    NSString *previous=nil;
    if(first){
        [ud removePersistentDomainForName:suite];
        assert(!AresReadTabLayout(ud));
        assert(AresStoreTabLayout(ud,ids,order,hidden,@"messages"));
        [ud setObject:launchID forKey:markerKey];
    }else{
        previous=[ud stringForKey:markerKey];
        assert(previous.length && ![previous isEqualToString:launchID]);
    }
    NSDictionary *layout=AresReadTabLayout(ud);
    assert([layout[@"order"] isEqual:order]);
    assert(([layout[@"hidden"] isEqual:@[@"music"]]));
    TestFixtureTabs(parent,layout);
    TestSyntheticResponses();
    // Existing generated-file tests now execute on iOS, against the actual dylib.
    TestPhotoPolicy();TestAudioExport();
    if(second){
        AresResetTabLayout(ud);assert(!AresReadTabLayout(ud));
        [ud removePersistentDomainForName:suite];
    }
    // Explicit synchronization is confined to the cross-process test harness.
    assert([ud synchronize]);
    assert(!AresVerifiedHost());
    return @{@"phase":first?@"first":@"relaunch",
             @"layout_state":first?@"saved":@"restored_and_reset",
             @"previous_launch_id":previous?:NSNull.null,
             @"account_used":@NO,@"vk_network_used":@NO,
             @"cases":@[@"public UIKit tab projection and selection", @"invalid layout leaves fixture unchanged",
                        @"cross-process local layout persistence", @"synthetic HTTP and retry policy",
                        @"generated PNG validation and batch limits", @"generated WAV staging and cleanup"]};
}
