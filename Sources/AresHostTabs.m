#import "AresHost.h"
#import "AresHostProbe.h"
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
static BOOL quarantined[2],startupAttempted,busy;
static AresStatus CustomStatus(void);
static void PresentCustomization(UIViewController *presenter,UIViewController *main);
static void ResetCustomization(void);
static int Kind(NSString *key){return [key isEqualToString:@"StartupTab"]?0:[key isEqualToString:@"MsgBadge"]?1:[key isEqualToString:@"ActiveTabs"]?2:-1;}
BOOL AresHostTabSetting(NSString *key){return Kind(key)>=0;}
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static AresStatus Own(NSString *cls,NSString *sel,NSString *abi,Class base,Method *out){return AresOwnMethod(cls,sel,abi,base,out);}
static AresStatus Check(int kind,Method *out){
    if(kind<0)return ARES_UNIMPLEMENTED;
    if(kind==2)return CustomStatus();
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantined[kind])return ARES_QUARANTINED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    Method m=NULL;AresStatus s=Own(Main,kind==0?@"viewDidAppear:":@"viewDidLayoutSubviews",kind==0?@"v20@0:8B16":@"v16@0:8",UIViewController.class,&m);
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
static void ApplyStartup(UIViewController *main){
    if(startupAttempted || !NSThread.isMainThread || !Exact(main,Main) || !main.viewIfLoaded.window ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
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
    UIViewController *root=RootOf(vc);
    BOOL noModal=!main.presentedViewController && !vc.presentedViewController && !root.presentedViewController &&
      !main.transitionCoordinator && !vc.transitionCoordinator && !root.transitionCoordinator && !main.isBeingDismissed;
    if(!AresStartupMaySwitch([controllers firstObject]==selected,noModal,atRoot,target.target!=selected,YES))return;
    Method allow=NULL,set=NULL;
    if(Own(Main,@"shouldSelectViewController:",@"B24@0:8@16",UIViewController.class,&allow)!=ARES_READY ||
       Own(Main,@"setSelectedViewController:",@"v24@0:8@16",UIViewController.class,&set)!=ARES_READY)return;
    if(!((BOOL(*)(id,SEL,id))method_getImplementation(allow))(main,method_getName(allow),target.target))return;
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
static AresStatus Install(int kind){
    Method m=NULL;AresStatus s=Check(kind,&m);if(s!=ARES_READY)return s;
    if(hooks[kind])return ARES_READY;
    IMP previous=method_getImplementation(m);SEL selector=method_getName(m);if(!previous)return ARES_INIT_FAILED;
    IMP hook=kind==0?imp_implementationWithBlock(^void(UIViewController *main,BOOL animated){
        ((void(*)(id,SEL,BOOL))previous)(main,selector,animated);
        ApplyStartup(main);
    }):imp_implementationWithBlock(^void(UIViewController *main){
        ((void(*)(id,SEL))previous)(main,selector);ApplyBadge(main);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,previous,hook)){imp_removeBlock(hook);quarantined[kind]=YES;return ARES_QUARANTINED;}
    hooks[kind]=hook;
    if(kind==1 && !badgeStates)badgeStates=[NSMapTable weakToStrongObjectsMapTable];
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
    if(AresTabIdentifier([NSUserDefaults.standardUserDefaults objectForKey:StartupKey]))Install(0);
    if(AresBadgeText([NSUserDefaults.standardUserDefaults objectForKey:BadgeKey]).length)Install(1);
}
void AresResetHostTabSettings(void){
    if(!NSThread.isMainThread)return;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:StartupKey];[NSUserDefaults.standardUserDefaults removeObjectForKey:BadgeKey];
    startupAttempted=YES;RestoreBadges();ResetCustomization();
}


// Native current-items customization, explicitly requested by the user.
// No inferred item classes, no replacement of account or navigation data.
static IMP customHook,customOriginal;
static SEL customSelector;
static BOOL customBusy,customQuarantine;
static __weak UIViewController *customMain;
static NSArray *customSource,*customApplied;
static NSSet<NSString *> *customHidden;
static void InvalidateCustomization(void){
    customMain=nil;customSource=nil;customApplied=nil;customHidden=nil;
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
        if(NSThread.isMainThread && !customBusy && customMain==main)InvalidateCustomization();
        ((void(*)(id,SEL,id,BOOL))previous)(main,selector,items,animated);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,previous,hook)){imp_removeBlock(hook);customQuarantine=YES;return ARES_QUARANTINED;}
    customOriginal=previous;customSelector=selector;customHook=hook;return ARES_READY;
}
static BOOL ApplyCustomization(UIViewController *main,NSArray *source,NSArray *expected,NSSet<NSString *> *hidden){
    if(!NSThread.isMainThread || customBusy || !main.viewIfLoaded.window || main.isBeingDismissed ||
       main.transitionCoordinator || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
       InstallCustomization()!=ARES_READY || !SameItems(Get(main,Main,@"currentItems",UIViewController.class),expected))return NO;
    NSArray<AresTabChoice *> *choices=SourceChoices(source);
    if(choices.count!=source.count)return NO;
    NSArray *ids=[choices valueForKey:@"identifier"];
    NSString *selected=SelectedID(main,choices);
    NSArray *visible=AresVisibleTabIDs(ids,hidden,selected);
    if(!visible)return NO;
    NSMutableArray *newItems=[NSMutableArray arrayWithCapacity:visible.count];
    for(AresTabChoice *c in choices)if([visible containsObject:c.identifier])[newItems addObject:c.item];
    if(newItems.count!=visible.count)return NO;
    customBusy=YES;
    ((void(*)(id,SEL,id,BOOL))customOriginal)(main,customSelector,[newItems copy],NO);
    customBusy=NO;
    id actual=Get(main,Main,@"currentItems",UIViewController.class);
    // If the host normalized/rebuilt these objects, do not attempt a second
    // mutation based on an unverified array. The native state remains authoritative.
    if(!SameItems(actual,newItems)){InvalidateCustomization();return NO;}
    if(!hidden.count){InvalidateCustomization();return YES;}
    customMain=main;customSource=[source copy];customApplied=[actual copy];customHidden=[hidden copy];return YES;
}
static void PresentCustomization(UIViewController *p,UIViewController *main){
    if(!p.viewIfLoaded.window || p.presentedViewController || CustomStatus()!=ARES_READY)return;
    id current=Get(main,Main,@"currentItems",UIViewController.class);
    if(customMain!=main || !SameItems(current,customApplied))InvalidateCustomization();
    NSArray *source=customSource?:current;
    NSArray<AresTabChoice *> *choices=SourceChoices(source);
    NSString *selected=SelectedID(main,choices);
    if(!selected || !choices.count || choices.count>6){Explain(p,@"Отображаемые вкладки",@"Не удалось подтвердить штатный список вкладок.");return;}
    NSArray *expected=[current copy];NSSet *hidden=customHidden?:[NSSet set];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Отображаемые вкладки" message:@"Выберите вкладку, чтобы скрыть или вернуть её. Текущая вкладка остаётся доступной. Изменения действуют до штатной перестройки панели или перезапуска." preferredStyle:UIAlertControllerStyleAlert];
    __weak UIViewController *wp=p,*wm=main;
    for(AresTabChoice *choice in choices){
        NSString *identifier=choice.identifier;BOOL isHidden=[hidden containsObject:identifier];
        if([identifier isEqualToString:selected])continue;
        NSString *title=[NSString stringWithFormat:@"%@: %@",isHidden?@"Показать":@"Скрыть",choice.title];
        [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
            NSMutableSet *next=[hidden mutableCopy];if(isHidden)[next removeObject:identifier];else [next addObject:identifier];
            dispatch_async(dispatch_get_main_queue(),^{
                UIViewController *target=wm;
                BOOL ok=target && ApplyCustomization(target,source,expected,next);
                if(!ok)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{Explain(wp,@"Вкладки",@"Штатная панель изменилась или не поддержала настройку.");});
            });
        }]];
    }
    if(hidden.count)[a addAction:[UIAlertAction actionWithTitle:@"Показать все" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        dispatch_async(dispatch_get_main_queue(),^{if(wm)ApplyCustomization(wm,source,expected,[NSSet set]);});
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
static void ResetCustomization(void){
    if(customMain && customSource && customApplied && CustomStatus()==ARES_READY)
        ApplyCustomization(customMain,customSource,customApplied,[NSSet set]);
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
