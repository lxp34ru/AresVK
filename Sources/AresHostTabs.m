#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresHostBrand.h"
#import "AresRuntime.h"
#import "AresTabPolicy.h"
#import <objc/runtime.h>
static NSString *const Main=@"VKMMainController";
static NSString *const Item=@"MainTabBarItem";
static NSString *const Controller=@"MainTabBarController";
static NSString *const ExtrasItem=@"SEExtrasTabBarItem";
static NSString *const StartupKey=@"AresVK.StartupTab.v1";
static NSString *const BadgeKey=@"AresVK.MsgBadge.v1";
static IMP hooks[2];
static BOOL quarantined[2],startupAttempted,busy,layoutRestoreAttempted;
static void TryRestoreCustomization(UIViewController *main);
static AresStatus CustomStatus(void);
static void PresentCustomization(UIViewController *presenter,UIViewController *main);
static void ResetCustomization(void);
static int Kind(NSString *key){return [key isEqualToString:@"StartupTab"]?0:[key isEqualToString:@"MsgBadge"]?1:[key isEqualToString:@"ActiveTabs"]?2:-1;}
BOOL AresHostTabSetting(NSString *key){return Kind(key)>=0;}
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static AresStatus Own(NSString *cls,NSString *sel,NSString *abi,Class base,Method *out){return AresOwnMethod(cls,sel,abi,base,out);}
static AresStatus CheckMainLayout(Method *out){
    if(quarantined[1])return ARES_QUARANTINED;
    Method m=NULL;
    AresStatus status=Own(Main,@"viewDidLayoutSubviews",@"v16@0:8",UIViewController.class,&m);
    if(status!=ARES_READY)return status;
    if(hooks[1] && method_getImplementation(m)!=hooks[1])return ARES_QUARANTINED;
    if(out)*out=m;
    return ARES_READY;
}
AresStatus AresMainLayoutStatus(void){return CheckMainLayout(NULL);}
static AresStatus Check(int kind,Method *out){
    if(kind<0)return ARES_UNIMPLEMENTED;
    if(kind==2)return CustomStatus();
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantined[kind])return ARES_QUARANTINED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    Method m=NULL;
    AresStatus s=kind==0?Own(Main,@"viewDidAppear:",@"v20@0:8B16",UIViewController.class,&m):CheckMainLayout(&m);
    if(s!=ARES_READY)return s;
    if(hooks[kind] && method_getImplementation(m)!=hooks[kind])return ARES_QUARANTINED;
    for(NSString *sel in @[@"viewControllers",@"currentItems",@"selectedViewController"]){
        s=Own(Main,sel,@"@16@0:8",UIViewController.class,NULL);if(s!=ARES_READY)return s;
    }
    for(NSString *sel in @[@"item",@"controller"]){s=Own(Item,sel,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;}
    s=Own(Item,@"isStub",@"B16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    for(NSString *sel in @[@"root",@"statName"]){s=Own(Controller,sel,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;}
    s=Own(Controller,@"isStub",@"B16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    if(kind==0){
        s=Own(Main,@"shouldSelectViewController:",@"B24@0:8@16",UIViewController.class,NULL);if(s!=ARES_READY)return s;
        s=Own(Main,@"setSelectedViewController:",@"v24@0:8@16",UIViewController.class,NULL);if(s!=ARES_READY)return s;
    }else{
        s=Own(Main,@"dialogsController",@"@16@0:8",UIViewController.class,NULL);if(s!=ARES_READY)return s;
    }
    if(out)*out=m;return ARES_READY;
}
AresStatus AresHostTabStatus(NSString *key){return Check(Kind(key),NULL);}
static id Get(id target,NSString *name,NSString *selector,Class base){
    if(!Exact(target,name))return nil;
    Method m=NULL;if(Own(name,selector,@"@16@0:8",base,&m)!=ARES_READY)return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static BOOL IsStub(id target,NSString *name){
    if(!Exact(target,name))return YES;
    Method m=NULL;if(Own(name,@"isStub",@"B16@0:8",NSObject.class,&m)!=ARES_READY)return YES;
    return ((BOOL(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
@interface AresTabChoice:NSObject
@property(nonatomic,copy) NSString *identifier,*title;
@property(nonatomic,strong) UIViewController *target,*root;
@property(nonatomic,strong) id item;
@end
@implementation AresTabChoice
@end
static UIViewController *RootOf(UIViewController *vc){
    if([vc isKindOfClass:UINavigationController.class])return ((UINavigationController *)vc).viewControllers.firstObject;
    return vc;
}
static NSString *TitleOf(id item,UIViewController *root){
    id title=nil;
    if([item isKindOfClass:UITabBarItem.class])title=((UITabBarItem *)item).title;
    else if(Exact(item,ExtrasItem))title=Get(item,ExtrasItem,@"title",NSObject.class);
    if(![title isKindOfClass:NSString.class] || ![title length])title=root.title;
    if(![title isKindOfClass:NSString.class] || ![title length] || [title length]>80)return nil;
    return [title copy];
}
static NSArray<AresTabChoice *> *Choices(UIViewController *main){
    if(!NSThread.isMainThread || !Exact(main,Main))return @[];
    id controllers=Get(main,Main,@"viewControllers",UIViewController.class);
    id items=Get(main,Main,@"currentItems",UIViewController.class);
    if(![controllers isKindOfClass:NSArray.class] || ![items isKindOfClass:NSArray.class] ||
       ![controllers count] || [controllers count]>12 || [items count]>12)return @[];
    NSMutableArray *out=[NSMutableArray array];
    NSMutableSet *ids=[NSMutableSet set],*targets=[NSMutableSet set];
    for(id item in items){
        if(!Exact(item,Item) || IsStub(item,Item))continue;
        id wrapper=Get(item,Item,@"controller",NSObject.class);
        if(!Exact(wrapper,Controller) || IsStub(wrapper,Controller))continue;
        id root=Get(wrapper,Controller,@"root",NSObject.class);
        NSString *identifier=AresTabIdentifier(Get(wrapper,Controller,@"statName",NSObject.class));
        if(![root isKindOfClass:UIViewController.class] || !identifier)continue;
        UIViewController *match=nil;
        for(id c in controllers){
            if(![c isKindOfClass:UIViewController.class])return @[];
            if(c==root || RootOf(c)==root || (RootOf(root) && RootOf(c)==RootOf(root))){
                if(match)return @[];match=c;
            }
        }
        if(!match)continue;
        id nativeItem=Get(item,Item,@"item",NSObject.class);
        NSString *title=TitleOf(nativeItem,RootOf(root));if(!title)continue;
        NSValue *identity=[NSValue valueWithNonretainedObject:match];
        if([ids containsObject:identifier] || [targets containsObject:identity])return @[];
        [ids addObject:identifier];[targets addObject:identity];
        AresTabChoice *choice=[AresTabChoice new];choice.identifier=identifier;choice.title=title;choice.target=match;choice.root=RootOf(root);choice.item=nativeItem;
        [out addObject:choice];
    }
    return out;
}
static UIViewController *FindMain(UIViewController *presenter){
    UIWindow *window=presenter.viewIfLoaded.window;if(!window || !window.rootViewController)return nil;
    NSMutableArray<UIViewController *> *q=[NSMutableArray arrayWithObject:window.rootViewController];
    UIViewController *match=nil;
    for(NSUInteger i=0;i<q.count;i++){
        UIViewController *vc=q[i];
        if(Exact(vc,Main)){if(match && match!=vc)return nil;match=vc;}
        if(q.count+vc.childViewControllers.count>128)return nil;
        [q addObjectsFromArray:vc.childViewControllers];
    }
    return match;
}
static BOOL ForegroundTabWindow(UIViewController *main){
    UIWindow *window=main.viewIfLoaded.window;
    return window.isKeyWindow && window.windowScene.activationState==UISceneActivationStateForegroundActive &&
        UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
}
static BOOL UnobstructedTabRoot(UIViewController *main,UIViewController *selected){
    UIViewController *root=RootOf(selected);
    if(!root || root.viewIfLoaded.window!=main.viewIfLoaded.window ||
       selected.presentedViewController || root.presentedViewController ||
       selected.transitionCoordinator || root.transitionCoordinator || selected.isBeingDismissed || root.isBeingDismissed)return NO;
    // A containing controller may own the presentation even when the main screen does not.
    for(UIViewController *owner=main;owner;owner=owner.parentViewController){
        if(owner.presentedViewController || owner.transitionCoordinator || owner.isBeingDismissed)return NO;
    }
    return YES;
}
static void ApplyStartup(UIViewController *main){
    if(startupAttempted || !NSThread.isMainThread || !Exact(main,Main) || !ForegroundTabWindow(main))return;
    startupAttempted=YES;
    NSString *wanted=AresTabIdentifier([NSUserDefaults.standardUserDefaults objectForKey:StartupKey]);
    if(!wanted || Check(0,NULL)!=ARES_READY)return;
    NSArray<AresTabChoice *> *choices=Choices(main);
    AresTabChoice *target=nil;
    for(AresTabChoice *c in choices)if([c.identifier isEqualToString:wanted]){target=c;break;}
    if(!target)return;
    id controllers=Get(main,Main,@"viewControllers",UIViewController.class);
    id selected=Get(main,Main,@"selectedViewController",UIViewController.class);
    if(![controllers isKindOfClass:NSArray.class] || ![selected isKindOfClass:UIViewController.class])return;
    UIViewController *vc=selected;
    BOOL atRoot=![vc isKindOfClass:UINavigationController.class] || ((UINavigationController *)vc).viewControllers.count==1;
    if(!AresStartupMaySwitch([controllers firstObject]==selected,UnobstructedTabRoot(main,vc),atRoot,target.target!=selected,YES))return;
    Method allow=NULL,set=NULL;
    if(Own(Main,@"shouldSelectViewController:",@"B24@0:8@16",UIViewController.class,&allow)!=ARES_READY ||
       Own(Main,@"setSelectedViewController:",@"v24@0:8@16",UIViewController.class,&set)!=ARES_READY)return;
    if(!((BOOL(*)(id,SEL,id))method_getImplementation(allow))(main,method_getName(allow),target.target))return;
    id current=Get(main,Main,@"viewControllers",UIViewController.class);
    if(![current isKindOfClass:NSArray.class] || [current firstObject]!=selected ||
       [current indexOfObjectIdenticalTo:target.target]==NSNotFound ||
       Get(main,Main,@"selectedViewController",UIViewController.class)!=selected ||
       ([vc isKindOfClass:UINavigationController.class] && ((UINavigationController *)vc).viewControllers.count!=1) ||
       !ForegroundTabWindow(main) || !UnobstructedTabRoot(main,vc))return;
    ((void(*)(id,SEL,id))method_getImplementation(set))(main,method_getName(set),target.target);
}
@interface AresBadgeState:NSObject
@property(nonatomic,copy,nullable) NSString *nativeValue,*appliedValue;
@end
@implementation AresBadgeState
@end
static NSMapTable *badgeStates;
static BOOL Same(NSString *a,NSString *b){return a==b || [a isEqualToString:b];}
static BOOL ReadBadge(id item,NSString **out){
    id value=nil;
    if([item isKindOfClass:UITabBarItem.class])value=((UITabBarItem *)item).badgeValue;
    else if(Exact(item,ExtrasItem)){
        Method m=NULL;
        if(Own(ExtrasItem,@"badgeValue",@"@16@0:8",NSObject.class,&m)!=ARES_READY)return NO;
        value=((id(*)(id,SEL))method_getImplementation(m))(item,method_getName(m));
    }else return NO;
    if(value && ![value isKindOfClass:NSString.class])return NO;
    if(out)*out=value;return YES;
}
static BOOL WriteBadge(id item,NSString *value){
    if([item isKindOfClass:UITabBarItem.class]){((UITabBarItem *)item).badgeValue=value;return YES;}
    if(Exact(item,ExtrasItem)){
        Method m=NULL;if(Own(ExtrasItem,@"setBadgeValue:",@"v24@0:8@16",NSObject.class,&m)!=ARES_READY)return NO;
        ((void(*)(id,SEL,id))method_getImplementation(m))(item,method_getName(m),value);return YES;
    }
    return NO;
}
static id DialogItem(UIViewController *main){
    id dialogs=Get(main,Main,@"dialogsController",UIViewController.class);
    if(![dialogs isKindOfClass:UIViewController.class])return nil;
    id found=nil;
    for(AresTabChoice *c in Choices(main))if(c.target==dialogs || c.root==dialogs || c.root==RootOf(dialogs)){
        if(found)return nil;found=c.item;
    }
    return found;
}
static void RestoreBadges(void){
    if(busy)return;busy=YES;
    for(id item in badgeStates.keyEnumerator.allObjects){
        AresBadgeState *s=[badgeStates objectForKey:item];NSString *current=nil;
        if(s && ReadBadge(item,&current) && Same(current,s.appliedValue))WriteBadge(item,s.nativeValue);
    }
    [badgeStates removeAllObjects];busy=NO;
}
static void ApplyBadge(UIViewController *main){
    if(busy || !NSThread.isMainThread || !Exact(main,Main) || !main.viewIfLoaded.window)return;
    NSString *pref=AresBadgeText([NSUserDefaults.standardUserDefaults objectForKey:BadgeKey]);
    if(!pref.length || Check(1,NULL)!=ARES_READY){RestoreBadges();return;}
    id item=DialogItem(main);if(!item){RestoreBadges();return;}
    // If a native rebuild replaced the message item, restore the previous item only
    // if our own value is still present. Never leave custom text on a reused tab.
    if(badgeStates.count && ![badgeStates objectForKey:item])RestoreBadges();
    NSString *current=nil;if(!ReadBadge(item,&current))return;
    NSString *desired=[pref isEqualToString:@" "]?nil:pref;
    busy=YES;
    AresBadgeState *state=[badgeStates objectForKey:item];
    if(!state || !Same(current,state.appliedValue)){
        if(Same(current,desired)){busy=NO;return;}
        state=[AresBadgeState new];state.nativeValue=current;
    }
    if(Same(current,desired) || WriteBadge(item,desired)){
        state.appliedValue=desired;[badgeStates setObject:state forKey:item];
    }
    busy=NO;
}
AresStatus AresInstallMainLayout(void){
    Method m=NULL;
    AresStatus status=CheckMainLayout(&m);
    if(status!=ARES_READY || hooks[1])return status;
    IMP previous=method_getImplementation(m);
    SEL selector=method_getName(m);
    if(!previous)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(UIViewController *main){
        ((void(*)(id,SEL))previous)(main,selector);
        if(!NSThread.isMainThread || !Exact(main,Main))return;
        if(badgeStates)ApplyBadge(main);
        AresApplyHostBrand(main);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,previous,hook)){
        imp_removeBlock(hook);quarantined[1]=YES;return ARES_QUARANTINED;
    }
    hooks[1]=hook;
    return ARES_READY;
}
static AresStatus Install(int kind){
    if(kind!=0 && kind!=1)return ARES_UNIMPLEMENTED;
    Method m=NULL;AresStatus s=Check(kind,&m);if(s!=ARES_READY)return s;
    if(kind==1){
        s=AresInstallMainLayout();
        if(s==ARES_READY && !badgeStates)badgeStates=[NSMapTable weakToStrongObjectsMapTable];
        return s;
    }
    if(hooks[kind])return ARES_READY;
    IMP previous=method_getImplementation(m);SEL selector=method_getName(m);if(!previous)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(UIViewController *main,BOOL animated){
        ((void(*)(id,SEL,BOOL))previous)(main,selector,animated);
        ApplyStartup(main);
        TryRestoreCustomization(main);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,previous,hook)){imp_removeBlock(hook);quarantined[kind]=YES;return ARES_QUARANTINED;}
    hooks[kind]=hook;
    return ARES_READY;
}
static void Explain(UIViewController *p,NSString *title,NSString *message){
    if(!p.viewIfLoaded.window || p.presentedViewController)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]];[p presentViewController:a animated:YES completion:nil];
}
void AresPresentHostTabSetting(NSString *key,UIViewController *p){
    int kind=Kind(key);
    if(kind<0 || Check(kind,NULL)!=ARES_READY || !p.viewIfLoaded.window || p.presentedViewController)return;
    UIViewController *main=FindMain(p);
    if(!main){Explain(p,@"Настройки вкладок",@"Не удалось определить штатную нижнюю панель ВК.");return;}
    if(kind==2){PresentCustomization(p,main);return;}
    __weak UIViewController *weak=p;__weak UIViewController *weakMain=main;
    if(kind==0){
        NSArray<AresTabChoice *> *choices=Choices(main);
        if(!choices.count || choices.count>6){Explain(p,@"Начальная вкладка",@"Не удалось подтвердить список доступных вкладок.");return;}
        NSString *current=AresTabIdentifier([NSUserDefaults.standardUserDefaults objectForKey:StartupKey]);
        UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Начальная вкладка" message:@"Применяется при следующем запуске, если штатный экран ВК позволяет безопасно переключиться." preferredStyle:UIAlertControllerStyleAlert];
        for(AresTabChoice *choice in choices){
            NSString *identifier=choice.identifier;NSString *title=[identifier isEqualToString:current]?[choice.title stringByAppendingString:@" ✓"]:choice.title;
            [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
                if(Install(0)!=ARES_READY)return;
                startupAttempted=YES;
                [NSUserDefaults.standardUserDefaults setObject:identifier forKey:StartupKey];
            }]];
        }
        [a addAction:[UIAlertAction actionWithTitle:@"По умолчанию" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[NSUserDefaults.standardUserDefaults removeObjectForKey:StartupKey];startupAttempted=YES;}]];
        [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        [p presentViewController:a animated:YES completion:nil];
    }else{
        id item=DialogItem(main);NSString *native=nil;
        if(!ReadBadge(item,&native)){Explain(p,@"Бейдж сообщений",@"Штатный элемент сообщений не удалось подтвердить.");return;}
        UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Бейдж сообщений" message:@"Пустое поле — штатный бейдж. Один пробел — скрыть. До 16 символов UTF-16." preferredStyle:UIAlertControllerStyleAlert];
        [a addTextFieldWithConfigurationHandler:^(UITextField *t){t.text=AresBadgeText([NSUserDefaults.standardUserDefaults objectForKey:BadgeKey])?:@"";t.placeholder=@"Штатный бейдж";}];
        __weak UIAlertController *wa=a;
        [a addAction:[UIAlertAction actionWithTitle:@"Сохранить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
            NSString *value=AresBadgeText(wa.textFields.firstObject.text);
            if(!value || Install(1)!=ARES_READY){
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{Explain(weak,@"Не удалось сохранить",@"Некорректный текст или несовместимый элемент ВК.");});return;
            }
            if(value.length)[NSUserDefaults.standardUserDefaults setObject:value forKey:BadgeKey];
            else [NSUserDefaults.standardUserDefaults removeObjectForKey:BadgeKey];
            if(value.length)ApplyBadge(weakMain);else RestoreBadges();
        }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        [p presentViewController:a animated:YES completion:nil];
    }
}
void AresRestoreHostTabSettings(void){
    if(!NSThread.isMainThread || !AresVerifiedHost())return;
    if(AresTabIdentifier([NSUserDefaults.standardUserDefaults objectForKey:StartupKey]) || AresReadTabLayout(NSUserDefaults.standardUserDefaults))Install(0);
    if(AresBadgeText([NSUserDefaults.standardUserDefaults objectForKey:BadgeKey]).length)Install(1);
}
void AresResetHostTabSettings(void){
    if(!NSThread.isMainThread)return;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:StartupKey];[NSUserDefaults.standardUserDefaults removeObjectForKey:BadgeKey];
    startupAttempted=YES;layoutRestoreAttempted=YES;AresResetTabLayout(NSUserDefaults.standardUserDefaults);RestoreBadges();ResetCustomization();
}


// Native current-items customization, explicitly requested by the user.
// No inferred item classes, no replacement of account or navigation data.
static IMP customHook,customOriginal;
static SEL customSelector;
static BOOL customBusy,customQuarantine;
static __weak UIViewController *customMain;
static NSArray *customSource,*customApplied;
static NSSet<NSString *> *customHidden;
static NSArray<NSString *> *customOrder;
static uint64_t customRevision;
static void InvalidateCustomization(void){
    customMain=nil;customSource=nil;customApplied=nil;customHidden=nil;customOrder=nil;customRevision++;
}
static BOOL SameItems(id a,id b){
    if(![a isKindOfClass:NSArray.class] || ![b isKindOfClass:NSArray.class] || [a count]!=[b count])return NO;
    for(NSUInteger i=0;i<[a count];i++)if([a objectAtIndex:i]!=[b objectAtIndex:i])return NO;
    return YES;
}
static AresStatus CustomStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(customQuarantine)return ARES_QUARANTINED;
    Method m=NULL;AresStatus s=Own(Main,@"setItems:animated:",@"v28@0:8@16B24",UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    if(customHook && method_getImplementation(m)!=customHook)return ARES_QUARANTINED;
    for(NSString *sel in @[@"currentItems",@"selectedViewController",@"viewControllers"]){
        s=Own(Main,sel,@"@16@0:8",UIViewController.class,NULL);if(s!=ARES_READY)return s;
    }
    for(NSString *sel in @[@"item",@"controller"]){s=Own(Item,sel,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;}
    s=Own(Item,@"isStub",@"B16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    for(NSString *sel in @[@"root",@"statName"]){s=Own(Controller,sel,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;}
    return Own(Controller,@"isStub",@"B16@0:8",NSObject.class,NULL);
}
static NSArray<AresTabChoice *> *SourceChoices(NSArray *source){
    if(![source isKindOfClass:NSArray.class] || !source.count || source.count>6)return @[];
    NSMutableArray *out=[NSMutableArray array];NSMutableSet *identities=[NSMutableSet set],*roots=[NSMutableSet set];
    for(id item in source){
        if(!Exact(item,Item) || IsStub(item,Item))return @[];
        id wrapper=Get(item,Item,@"controller",NSObject.class);
        if(!Exact(wrapper,Controller) || IsStub(wrapper,Controller))return @[];
        id root=Get(wrapper,Controller,@"root",NSObject.class);
        if(![root isKindOfClass:UIViewController.class])return @[];
        UIViewController *r=RootOf(root);if(!r)return @[];
        NSString *identifier=AresTabIdentifier(Get(wrapper,Controller,@"statName",NSObject.class));
        NSString *title=TitleOf(Get(item,Item,@"item",NSObject.class),r);
        NSValue *identity=[NSValue valueWithNonretainedObject:r];
        if(!identifier || !title || [identities containsObject:identifier] || [roots containsObject:identity])return @[];
        [identities addObject:identifier];[roots addObject:identity];
        AresTabChoice *choice=[AresTabChoice new];choice.identifier=identifier;choice.title=title;choice.root=r;choice.item=item;
        [out addObject:choice];
    }
    return out;
}
static NSString *SelectedID(UIViewController *main,NSArray<AresTabChoice *> *choices){
    id selected=Get(main,Main,@"selectedViewController",UIViewController.class);
    if(![selected isKindOfClass:UIViewController.class])return nil;
    UIViewController *root=RootOf(selected);if(!root)return nil;
    NSString *found=nil;
    for(AresTabChoice *choice in choices)if(choice.root==root){
        if(found)return nil;found=choice.identifier;
    }
    return found;
}
static AresStatus InstallCustomization(void){
    AresStatus s=CustomStatus();if(s!=ARES_READY)return s;
    if(customHook)return ARES_READY;
    Method m=NULL;s=Own(Main,@"setItems:animated:",@"v28@0:8@16B24",UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    IMP previous=method_getImplementation(m);SEL selector=method_getName(m);if(!previous)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(UIViewController *main,id items,BOOL animated){
        // Native rebuilds own their state. Drop our snapshot BEFORE a native change;
        // never reuse old account/controller objects across a host rebuild.
        if(NSThread.isMainThread && !customBusy && Exact(main,Main))InvalidateCustomization();
        ((void(*)(id,SEL,id,BOOL))previous)(main,selector,items,animated);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,previous,hook)){imp_removeBlock(hook);customQuarantine=YES;return ARES_QUARANTINED;}
    customOriginal=previous;customSelector=selector;customHook=hook;return ARES_READY;
}
static BOOL ApplyCustomization(UIViewController *main,NSArray *source,NSArray *expected,NSArray<NSString *> *order,NSSet<NSString *> *hidden,NSString *expectedSelection,uint64_t revision){
    if(!NSThread.isMainThread || customBusy || revision!=customRevision || !Exact(main,Main) ||
       !main.viewIfLoaded.window || main.isBeingDismissed || main.transitionCoordinator ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
       InstallCustomization()!=ARES_READY || !SameItems(Get(main,Main,@"currentItems",UIViewController.class),expected))return NO;
    NSArray<AresTabChoice *> *choices=SourceChoices(source);
    if(!choices.count || choices.count!=source.count)return NO;
    NSArray *ids=[choices valueForKey:@"identifier"];
    NSString *selected=SelectedID(main,choices);
    if(!selected || ![selected isEqualToString:expectedSelection])return NO;
    NSArray *visible=AresOrderedVisibleTabIDs(ids,order,hidden,selected);
    if(!visible)return NO;
    NSMutableDictionary *byID=[NSMutableDictionary dictionaryWithCapacity:choices.count];
    for(AresTabChoice *c in choices)byID[c.identifier]=c.item;
    NSMutableArray *newItems=[NSMutableArray arrayWithCapacity:visible.count];
    for(NSString *identifier in visible){
        id item=byID[identifier];if(!item)return NO;[newItems addObject:item];
    }
    if(!SameItems(expected,newItems)){
        customBusy=YES;
        ((void(*)(id,SEL,id,BOOL))customOriginal)(main,customSelector,[newItems copy],NO);
        customBusy=NO;
    }
    id actual=Get(main,Main,@"currentItems",UIViewController.class);
    // Verify both the native projection and selected root. If the host changed
    // either, stop rather than repeatedly mutating an unknown composition.
    if(!SameItems(actual,newItems) || ![SelectedID(main,choices) isEqualToString:selected]){
        InvalidateCustomization();return NO;
    }
    if(!hidden.count && [order isEqualToArray:ids]){InvalidateCustomization();return YES;}
    customMain=main;customSource=[source copy];customApplied=[actual copy];
    customHidden=[hidden copy];customOrder=[order copy];customRevision++;return YES;
}

// Only stable IDs and display titles enter the editor; native objects are weakly
// captured separately and resolved only after verifying the composition revision.
static NSPointerArray *WeakItems(NSArray *items){
    NSPointerArray *weak=[NSPointerArray weakObjectsPointerArray];
    for(id item in items)[weak addPointer:(__bridge void *)item];
    return weak;
}
static NSArray *LiveItems(NSPointerArray *weak){
    NSArray *items=weak.allObjects;
    return items.count==weak.count?items:nil;
}

static void TryRestoreCustomization(UIViewController *main){
    if(layoutRestoreAttempted || !NSThread.isMainThread || !Exact(main,Main) ||
       !ForegroundTabWindow(main))return;
    NSDictionary *saved=AresReadTabLayout(NSUserDefaults.standardUserDefaults);
    if(!saved){layoutRestoreAttempted=YES;return;}
    NSString *startup=AresTabIdentifier([NSUserDefaults.standardUserDefaults objectForKey:StartupKey]);
    // Do not race the existing startup choice or apply a second navigation change.
    if(startup && !startupAttempted)return;
    layoutRestoreAttempted=YES; // Never retry later during ordinary navigation.
    if(customBusy || customSource || customApplied || main.isBeingDismissed ||
       main.presentedViewController || main.transitionCoordinator || InstallCustomization()!=ARES_READY)return;
    id current=Get(main,Main,@"currentItems",UIViewController.class);
    NSArray<AresTabChoice *> *choices=SourceChoices(current);
    if(!choices.count || choices.count!=[current count])return;
    NSArray *ids=[choices valueForKey:@"identifier"];
    NSString *selected=SelectedID(main,choices);
    if(!selected)return;
    id controllers=Get(main,Main,@"viewControllers",UIViewController.class);
    id chosen=Get(main,Main,@"selectedViewController",UIViewController.class);
    if(![controllers isKindOfClass:NSArray.class] || ![chosen isKindOfClass:UIViewController.class])return;
    UIViewController *vc=chosen;
    BOOL atRoot=![vc isKindOfClass:UINavigationController.class] || ((UINavigationController *)vc).viewControllers.count==1;
    if(!atRoot || !UnobstructedTabRoot(main,vc))return;
    if(startup ? ![startup isEqualToString:selected] : [controllers firstObject]!=chosen)return;
    NSDictionary *layout=AresTabLayoutForSource(saved,ids,selected);
    if(!layout)return;
    // Use only current native objects and do not write a preference on automatic restore.
    ApplyCustomization(main,current,current,layout[@"order"],[NSSet setWithArray:layout[@"hidden"]],selected,customRevision);
}
void AresRestoreHostTabsIfReady(void){
    if((startupAttempted && layoutRestoreAttempted) || !NSThread.isMainThread || !AresVerifiedHost())return;
    UIViewController *presenter=AresVisiblePresenter();
    UIViewController *main=presenter?FindMain(presenter):nil;
    if(main){
        ApplyStartup(main);
        TryRestoreCustomization(main);
    }
}

@interface AresTabEditor:UITableViewController
@property(nonatomic,copy) NSArray<NSString *> *sourceIDs;
@property(nonatomic,copy) NSDictionary<NSString *,NSString *> *titles;
@property(nonatomic,strong) NSMutableArray<NSString *> *order;
@property(nonatomic,strong) NSMutableSet<NSString *> *hidden;
@property(nonatomic,copy) NSString *selected;
@property(nonatomic,copy) void (^commit)(NSArray<NSString *> *,NSSet<NSString *> *);
@end
@implementation AresTabEditor
- (void)viewDidLoad{
    [super viewDidLoad];self.title=@"Отображаемые вкладки";
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelEdit)];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSave target:self action:@selector(saveEdit)];
    self.tableView.allowsSelectionDuringEditing=YES;
    self.tableView.allowsMultipleSelectionDuringEditing=NO;
    [self setEditing:YES animated:NO];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView{return 2;}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section{return section==0?(NSInteger)self.order.count:1;}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section{return section==0?@"Порядок и видимость":nil;}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section{
    return section==0?@"Перетаскивайте вкладки за правый край. Нажмите на вкладку, чтобы скрыть или вернуть её. Текущую вкладку скрыть нельзя. Настройки сохраняются; при несовместимом составе панели применяется штатный порядок.":nil;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath{
    UITableViewCell *cell=[tableView dequeueReusableCellWithIdentifier:@"AresTabEdit"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"AresTabEdit"];
    cell.textLabel.textColor=UIColor.labelColor;cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    cell.accessoryType=UITableViewCellAccessoryNone;cell.editingAccessoryType=UITableViewCellAccessoryNone;
    cell.showsReorderControl=indexPath.section==0;
    cell.selectionStyle=UITableViewCellSelectionStyleDefault;
    if(indexPath.section==1){
        cell.textLabel.text=@"Восстановить исходный порядок";cell.detailTextLabel.text=@"Показать все вкладки";
        cell.textLabel.textColor=self.view.tintColor;return cell;
    }
    NSString *identifier=self.order[(NSUInteger)indexPath.row];
    BOOL selected=[identifier isEqualToString:self.selected],hidden=[self.hidden containsObject:identifier];
    cell.textLabel.text=self.titles[identifier]?:identifier;
    cell.detailTextLabel.text=selected?@"Текущая · отображается":(hidden?@"Скрыта":@"Отображается");
    if(hidden)cell.textLabel.textColor=UIColor.secondaryLabelColor;
    cell.selectionStyle=selected?UITableViewCellSelectionStyleNone:UITableViewCellSelectionStyleDefault;
    return cell;
}
- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath{return indexPath.section==0;}
- (UITableViewCellEditingStyle)tableView:(UITableView *)tableView editingStyleForRowAtIndexPath:(NSIndexPath *)indexPath{return UITableViewCellEditingStyleNone;}
- (BOOL)tableView:(UITableView *)tableView shouldIndentWhileEditingRowAtIndexPath:(NSIndexPath *)indexPath{return NO;}
- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)indexPath{return indexPath.section==0;}
- (NSIndexPath *)tableView:(UITableView *)tableView targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)source toProposedIndexPath:(NSIndexPath *)proposed{
    return proposed.section==0?proposed:[NSIndexPath indexPathForRow:(NSInteger)self.order.count-1 inSection:0];
}
- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)source toIndexPath:(NSIndexPath *)destination{
    if(source.section || destination.section || source.row<0 || destination.row<0 ||
       (NSUInteger)source.row>=self.order.count || (NSUInteger)destination.row>=self.order.count){[tableView reloadData];return;}
    NSString *identifier=self.order[(NSUInteger)source.row];
    [self.order removeObjectAtIndex:(NSUInteger)source.row];[self.order insertObject:identifier atIndex:(NSUInteger)destination.row];
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if(indexPath.section==1){
        self.order=[self.sourceIDs mutableCopy];[self.hidden removeAllObjects];[tableView reloadData];return;
    }
    if(indexPath.row<0 || (NSUInteger)indexPath.row>=self.order.count)return;
    NSString *identifier=self.order[(NSUInteger)indexPath.row];if([identifier isEqualToString:self.selected])return;
    if([self.hidden containsObject:identifier])[self.hidden removeObject:identifier];else [self.hidden addObject:identifier];
    [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
}
- (void)cancelEdit{self.commit=nil;[self dismissViewControllerAnimated:YES completion:nil];}
- (void)saveEdit{
    NSArray *ids=self.sourceIDs;
    NSArray *order=[self.order copy];NSSet *hidden=[self.hidden copy];
    if(!AresOrderedVisibleTabIDs(ids,order,hidden,self.selected))return;
    void (^commit)(NSArray *,NSSet *)=self.commit;self.commit=nil;
    [self dismissViewControllerAnimated:YES completion:^{if(commit)commit(order,hidden);}];
}
@end

static void PresentCustomization(UIViewController *p,UIViewController *main){
    if(!p.viewIfLoaded.window || p.presentedViewController || p.transitionCoordinator ||
       InstallCustomization()!=ARES_READY)return;
    id current=Get(main,Main,@"currentItems",UIViewController.class);
    if(customMain!=main || !SameItems(current,customApplied))InvalidateCustomization();
    NSArray *source=customSource?:current;
    NSArray<AresTabChoice *> *choices=SourceChoices(source);
    NSString *selected=SelectedID(main,choices);
    if(!selected || !choices.count || choices.count>6){Explain(p,@"Отображаемые вкладки",@"Не удалось подтвердить штатный список вкладок.");return;}
    NSArray *ids=[choices valueForKey:@"identifier"];
    NSArray *order=customOrder?:ids;NSSet *hidden=customHidden?:[NSSet set];
    if(!AresOrderedVisibleTabIDs(ids,order,hidden,selected)){
        Explain(p,@"Отображаемые вкладки",@"Штатная панель изменилась.");return;
    }
    layoutRestoreAttempted=YES;
    NSPointerArray *weakSource=WeakItems(source),*weakExpected=WeakItems(current);
    uint64_t revision=customRevision;
    NSMutableDictionary *titles=[NSMutableDictionary dictionary];
    for(AresTabChoice *choice in choices)titles[choice.identifier]=choice.title;
    __weak UIViewController *wp=p,*wm=main;
    AresTabEditor *editor=[[AresTabEditor alloc] initWithStyle:UITableViewStyleInsetGrouped];
    editor.sourceIDs=ids;editor.titles=titles;editor.order=[order mutableCopy];editor.hidden=[hidden mutableCopy];editor.selected=selected;
    editor.commit=^(NSArray<NSString *> *newOrder,NSSet<NSString *> *newHidden){
        UIViewController *target=wm;
        if(!target || revision!=customRevision){
            Explain(wp,@"Вкладки",@"Штатная панель изменилась или не поддержала настройку.");return;
        }
        NSArray *liveSource=LiveItems(weakSource),*liveExpected=LiveItems(weakExpected);
        if(!liveSource || !liveExpected || !ApplyCustomization(target,liveSource,liveExpected,newOrder,newHidden,selected,revision)){
            Explain(wp,@"Вкладки",@"Штатная панель изменилась или не поддержала настройку.");return;
        }
        if(!AresStoreTabLayout(NSUserDefaults.standardUserDefaults,ids,newOrder,newHidden,selected))
            Explain(wp,@"Вкладки",@"Не удалось сохранить порядок вкладок.");
    };
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:editor];
    nav.modalPresentationStyle=UIModalPresentationFormSheet;nav.view.tintColor=p.view.tintColor;
    [p presentViewController:nav animated:YES completion:nil];
}
static void ResetCustomization(void){
    if(customMain && customSource && customApplied && CustomStatus()==ARES_READY){
        NSArray<AresTabChoice *> *choices=SourceChoices(customSource);
        NSString *selected=SelectedID(customMain,choices);
        NSArray *order=[choices valueForKey:@"identifier"];
        if(selected)ApplyCustomization(customMain,customSource,customApplied,order,[NSSet set],selected,customRevision);
    }
    InvalidateCustomization();
}
static BOOL ContainsCustomizeAction(UIMenu *menu,NSUInteger depth){
    if(depth>12)return YES;
    for(UIMenuElement *item in menu.children){
        if([item isKindOfClass:UIAction.class] && [((UIAction *)item).identifier isEqualToString:@"AresVK.CustomizeTabs"])return YES;
        if([item isKindOfClass:UIMenu.class] && ContainsCustomizeAction((UIMenu *)item,depth+1))return YES;
    }
    return NO;
}
UIMenu *AresAppendTabCustomizationMenu(UIMenu *menu){
    if(![menu isKindOfClass:UIMenu.class] || CustomStatus()!=ARES_READY || ContainsCustomizeAction(menu,0))return menu;
    UIAction *a=[UIAction actionWithTitle:@"Настроить нижнее меню" image:[UIImage systemImageNamed:@"rectangle.split.3x1"] identifier:@"AresVK.CustomizeTabs" handler:^(UIAction *action){
        dispatch_async(dispatch_get_main_queue(),^{UIViewController *p=AresVisiblePresenter();if(p)AresPresentHostTabSetting(@"ActiveTabs",p);});
    }];
    return [menu menuByReplacingChildren:[menu.children arrayByAddingObject:a]];
}
