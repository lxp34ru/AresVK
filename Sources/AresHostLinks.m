#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresLinks.h"
#import "AresRuntime.h"
#import <objc/runtime.h>
typedef struct {
    __unsafe_unretained NSString *cls,*sel,*abi;
    int feature;
    IMP replacement;
} LinkRoute;
static LinkRoute routes[]={
    {@"VKMMainController",@"tabBarController:menuForItemAt:viewController:",@"@40@0:8@16q24@32",0,NULL},
    {@"VKMMainController",@"tabBarController:contextMenuForItemAt:viewController:",@"@40@0:8@16q24@32",0,NULL},
    {@"VKTextLinkHandler",@"handleURL:",@"B24@0:8@16",1,NULL}
};
static BOOL enabled[3],quarantine[3];
static NSString *const AutoKey=@"AresVK.AutoCheckCb.optin.v1";
static id autoObserver;
static BOOL didCheckAuto;
static NSUInteger autoEpoch;
static NSUInteger const routeCount=sizeof(routes)/sizeof(routes[0]);
static int Kind(NSString *key){
    if([key isEqualToString:@"AddCbAction"])return 0;
    if([key isEqualToString:@"SafariRedirect"])return 1;
    if([key isEqualToString:@"AutoCheckCb"])return 2;
    return -1;
}
static AresStatus Check(LinkRoute *route,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(route->cls,route->sel,route->abi,route->feature==0?UIViewController.class:NSObject.class,&m);
    if(s!=ARES_READY)return s;
    if(route->replacement && method_getImplementation(m)!=route->replacement)return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
static AresStatus Status(int k){
    if(k<0)return ARES_UNIMPLEMENTED;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantine[k])return ARES_QUARANTINED;
    if(k==2)return AresVerifiedHost()?ARES_READY:ARES_HOST_CHANGED;
    for(NSUInteger i=0;i<routeCount;i++)if(routes[i].feature==k){
        AresStatus s=Check(&routes[i],NULL);if(s!=ARES_READY)return s;
    }
    return ARES_READY;
}
AresStatus AresHostLinksStatus(NSString *key){return Status(Kind(key));}
BOOL AresHostLinksEnabled(NSString *key){int k=Kind(key);return k>=0 && enabled[k] && Status(k)==ARES_READY;}
static void Message(NSString *title,NSString *message){
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || [p isKindOfClass:UIAlertController.class])return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]];[p presentViewController:a animated:YES completion:nil];
}
static void OpenVKURL(NSURL *url){
    if(!url || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive ||
       (!AresHostLinksEnabled(@"AddCbAction") && !AresHostLinksEnabled(@"AutoCheckCb")))return;
    [UIApplication.sharedApplication openURL:url options:@{UIApplicationOpenURLOptionUniversalLinksOnly:@YES} completionHandler:^(BOOL success){
        if(!success)dispatch_async(dispatch_get_main_queue(),^{Message(@"Не удалось открыть ссылку",@"Система не передала ссылку приложению ВК. Ссылка не отправлялась в браузер.");});
    }];
}
static void EnterLink(void){
    if(!AresHostLinksEnabled(@"AddCbAction") && !AresHostLinksEnabled(@"AutoCheckCb"))return;
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator || [p isKindOfClass:UIAlertController.class])return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Перейти по ссылке" message:@"Введите или вставьте HTTPS-ссылку на ВКонтакте." preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *field){field.placeholder=@"Ссылка";field.keyboardType=UIKeyboardTypeURL;field.autocapitalizationType=UITextAutocapitalizationTypeNone;field.autocorrectionType=UITextAutocorrectionTypeNo;field.spellCheckingType=UITextSpellCheckingTypeNo;field.clearButtonMode=UITextFieldViewModeWhileEditing;}];
    __weak UIAlertController *wa=a;
    [a addAction:[UIAlertAction actionWithTitle:@"Открыть" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        NSURL *url=AresPublicVKURL(wa.textFields.firstObject.text?:@"");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if(!AresHostLinksEnabled(@"AddCbAction") && !AresHostLinksEnabled(@"AutoCheckCb"))return;
            if(url)OpenVKURL(url);else Message(@"Нет ссылки ВК",@"Проверьте адрес. Допустима HTTPS-ссылка на vk.com или vk.ru.");
        });
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
static void OpenClipboard(void){
    if((!AresHostLinksEnabled(@"AddCbAction") && !AresHostLinksEnabled(@"AutoCheckCb")) || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    NSString *value=UIPasteboard.generalPasteboard.string;
    NSURL *url=AresPublicVKURL(value?:@"");
    if(!url){EnterLink();return;}
    OpenVKURL(url);
}
static void AutoCheckClipboard(void){
    if(!enabled[2] || didCheckAuto || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    didCheckAuto=YES;NSUInteger epoch=autoEpoch;
    // Detection reveals no pasteboard contents, and never opens anything automatically.
    [UIPasteboard.generalPasteboard detectPatternsForPatterns:[NSSet setWithObject:UIPasteboardDetectionPatternProbableWebURL]
                                           completionHandler:^(NSSet<UIPasteboardDetectionPattern> *patterns,NSError *error){
        dispatch_async(dispatch_get_main_queue(),^{
            if(epoch!=autoEpoch || !AresHostLinksEnabled(@"AutoCheckCb") || error || ![patterns containsObject:UIPasteboardDetectionPatternProbableWebURL])return;
            UIViewController *p=AresVisiblePresenter();
            if(!p || p.presentedViewController || p.isBeingDismissed || [p isKindOfClass:UIAlertController.class])return;
            UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Ссылка в буфере обмена"
              message:@"Проверить и открыть ссылку ВКонтакте? Содержимое буфера будет прочитано только после подтверждения."
              preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"Не сейчас" style:UIAlertActionStyleCancel handler:nil]];
            [a addAction:[UIAlertAction actionWithTitle:@"Открыть" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
                dispatch_async(dispatch_get_main_queue(),^{if(epoch==autoEpoch)OpenClipboard();});
            }]];
            [p presentViewController:a animated:YES completion:nil];
        });
    }];
}
static BOOL HasAction(UIMenu *menu){
    for(UIMenuElement *item in menu.children){
        if([item isKindOfClass:UIAction.class] && [((UIAction *)item).identifier isEqualToString:@"AresVK.OpenClipboard"])return YES;
        if([item isKindOfClass:UIMenu.class] && HasAction((UIMenu *)item))return YES;
    }
    return NO;
}
static id AppendAction(id result){
    if(!NSThread.isMainThread || ![result isKindOfClass:UIMenu.class])return result;
    UIMenu *menu=AresAppendTabCustomizationMenu(result);
    if(!AresHostLinksEnabled(@"AddCbAction") || HasAction(menu))return menu;
    UIAction *a=[UIAction actionWithTitle:@"Открыть ссылку из буфера" image:[UIImage systemImageNamed:@"link"] identifier:@"AresVK.OpenClipboard" handler:^(UIAction *action){
        dispatch_async(dispatch_get_main_queue(),^{OpenClipboard();});
    }];
    return [menu menuByReplacingChildren:[menu.children arrayByAddingObject:a]];
}
static AresStatus Install(LinkRoute *r){
    Method m=NULL;AresStatus s=Check(r,&m);if(s!=ARES_READY)return s;
    if(r->replacement)return ARES_READY;
    IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return ARES_INIT_FAILED;
    IMP replacement=NULL;
    if(r->feature==0){
        replacement=imp_implementationWithBlock(^id(id target,id tab,NSInteger index,id vc){
            id result=((id(*)(id,SEL,id,NSInteger,id))original)(target,selector,tab,index,vc);
            return AppendAction(result);
        });
    }else{
        replacement=imp_implementationWithBlock(^BOOL(id target,id value){
            typedef BOOL(*Fn)(id,SEL,id);
            if(!NSThread.isMainThread || !AresHostLinksEnabled(@"SafariRedirect") || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)
                return ((Fn)original)(target,selector,value);
            NSURL *url=AresExternalWebURL(value);
            if(!url)return ((Fn)original)(target,selector,value);
            [UIApplication.sharedApplication openURL:url options:@{} completionHandler:^(BOOL success){
                if(!success)dispatch_async(dispatch_get_main_queue(),^{Message(@"Не удалось открыть ссылку",@"Системный браузер не смог открыть адрес.");});
            }];
            return YES;
        });
    }
    if(!replacement)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);return ARES_QUARANTINED;}
    r->replacement=replacement;return ARES_READY;
}
AresState AresRequestHostLinks(NSString *key,BOOL on){
    int k=Kind(key);if(k<0)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){
        enabled[k]=NO;
        if(k==2){autoEpoch++;didCheckAuto=NO;if(autoObserver){[NSNotificationCenter.defaultCenter removeObserver:autoObserver];autoObserver=nil;}
            [NSUserDefaults.standardUserDefaults setBool:NO forKey:AutoKey];}
        return AresRequest(Status(k),false);
    }
    AresStatus s=Status(k);if(s!=ARES_READY)return AresRequest(s,true);
    for(NSUInteger i=0;i<routeCount;i++)if(routes[i].feature==k){
        s=Install(&routes[i]);if(s!=ARES_READY){enabled[k]=NO;quarantine[k]=YES;return AresRequest(s,true);}
    }
    enabled[k]=YES;
    if(k==2){
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:AutoKey];
        autoEpoch++;didCheckAuto=NO;
        if(!autoObserver)autoObserver=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){AutoCheckClipboard();}];
        AutoCheckClipboard();
    }
    return AresRequest(ARES_READY,true);
}

void AresRestoreAutoClipboardCheck(void){
    if(!NSThread.isMainThread)return;
    if([NSUserDefaults.standardUserDefaults boolForKey:AutoKey])AresRequestHostLinks(@"AutoCheckCb",YES);
}

void AresInstallSharedTabContext(void){
    if(!NSThread.isMainThread || !AresVerifiedHost() || AresHostTabStatus(@"ActiveTabs")!=ARES_READY || Status(0)!=ARES_READY)return;
    // Share existing native tab-menu routes. No clipboard opt-in is changed.
    for(NSUInteger i=0;i<routeCount;i++)if(routes[i].feature==0){
        if(Install(&routes[i])!=ARES_READY){quarantine[0]=YES;enabled[0]=NO;return;}
    }
}
