#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresProfilePolicy.h"
#import <SafariServices/SafariServices.h>
#import <objc/runtime.h>
static NSString *const Header=@"_TtC12ADSierraMoss31ProfilePageHeaderViewController";
static NSString *const PhotoView=@"ProfilePhotoView";
static NSString *const ViewModel=@"ProfilePhotoViewModel";
static NSString *const Cedar=@"KUCedar.framework/KUCedar";
static NSString *const CedarUUID=@"f98257a747f335d584bf1b90c447cb59";
static IMP layoutHook;
static BOOL quarantine;
static unsigned enabled;
static char BindingKey;
static NSHashTable<UIViewController *> *headers;
static NSHashTable<UIButton *> *buttons;
enum{Pic=1,Info=2,Platform=4};
static unsigned Mask(NSString *key){
    if([key isEqualToString:@"ProfilePic"])return Pic;
    if([key isEqualToString:@"ProfileInfo"])return Info;
    if([key isEqualToString:@"ShowPlatform"])return Platform;
    return 0;
}
BOOL AresHostProfileFeature(NSString *key){return Mask(key)!=0;}
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static AresStatus Verify(NSString *name,NSString *selector,NSString *encoding,Class base,BOOL framework){
    if(framework){
        Class c=objc_lookUpClass(name.UTF8String);
        if(!c)return ARES_CLASS_MISSING;
        if(!AresVerifiedClassImage(c,Cedar,CedarUUID))return ARES_HOST_CHANGED;
    }
    return AresOwnMethod(name,selector,encoding,base,NULL);
}
static AresStatus Status(unsigned mask){
    if(!mask)return ARES_UNIMPLEMENTED;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantine)return ARES_QUARANTINED;
    Method layout=NULL;AresStatus s=AresOwnMethod(Header,@"viewDidLayoutSubviews",@"v16@0:8",UIViewController.class,&layout);
    if(s!=ARES_READY)return s;
    if(layoutHook && method_getImplementation(layout)!=layoutHook)return ARES_QUARANTINED;
    s=Verify(Header,@"profilePhotoViewForTransition",@"@16@0:8",UIViewController.class,NO);if(s!=ARES_READY)return s;
    for(NSString *sel in @[@"model",@"profileButton"]){s=Verify(PhotoView,sel,@"@16@0:8",UIView.class,NO);if(s!=ARES_READY)return s;}
    s=Verify(ViewModel,@"source",@"@16@0:8",NSObject.class,NO);if(s!=ARES_READY)return s;
    for(NSString *sel in @[@"name",@"uid"]){s=Verify(@"VKUser",sel,@"@16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;}
    s=Verify(@"VKUser",@"isHidden",@"B16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;
    if(mask==Pic){
        for(NSString *sel in @[@"photo",@"parsedPhoto"]){s=Verify(@"VKUser",sel,@"@16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;}
        for(NSString *sel in @[@"hidden",@"isPlaceholderPhoto",@"is_donut"]){s=Verify(@"VKPhoto",sel,@"B16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;}
        for(NSString *sel in @[@"originalVariant",@"restriction",@"blur_mask"]){s=Verify(@"VKPhoto",sel,@"@16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;}
        s=Verify(@"VKImageVariant",@"src",@"@16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;
    }else if(mask==Platform){
        s=Verify(@"VKUser",@"online_info",@"@16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;
        for(NSString *sel in @[@"visible",@"isOnlineMobile",@"isOnlineVKMe"]){s=Verify(@"VKOnlineInfo",sel,@"B16@0:8",NSObject.class,YES);if(s!=ARES_READY)return s;}
    }
    return ARES_READY;
}
AresStatus AresHostProfileStatus(NSString *key){return Status(Mask(key));}
BOOL AresHostProfileEnabled(NSString *key){unsigned mask=Mask(key);return mask && (enabled&mask) && Status(mask)==ARES_READY;}
static id Get(id target,NSString *name,NSString *selector,Class base,BOOL inherited,BOOL framework){
    if(!target || !NSThread.isMainThread)return nil;
    Class declared=objc_lookUpClass(name.UTF8String);
    if(!declared || (inherited?![target isKindOfClass:declared]:object_getClass(target)!=declared))return nil;
    if(framework && !AresVerifiedClassImage(declared,Cedar,CedarUUID))return nil;
    Method m=NULL;if(AresOwnMethod(name,selector,@"@16@0:8",base,&m)!=ARES_READY)return nil;
    SEL sel=method_getName(m);Method actual=class_getInstanceMethod(object_getClass(target),sel);
    if(!actual || method_getImplementation(actual)!=method_getImplementation(m))return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,sel);
}
static BOOL Flag(id target,NSString *name,NSString *selector,BOOL fallback){
    if(!Exact(target,name) || !AresVerifiedClassImage(object_getClass(target),Cedar,CedarUUID))return fallback;
    Method m=NULL;if(AresOwnMethod(name,selector,@"B16@0:8",NSObject.class,&m)!=ARES_READY)return fallback;
    return ((BOOL(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static UIButton *NativeButton(UIViewController *vc){
    id view=Get(vc,Header,@"profilePhotoViewForTransition",UIViewController.class,NO,NO);
    if(!Exact(view,PhotoView) && !Exact(view,@"ProfilePhotoViewWithStoriesBorder"))return nil;
    id button=Get(view,PhotoView,@"profileButton",UIView.class,YES,NO);
    if(![button isKindOfClass:UIButton.class] || ![button isDescendantOfView:view])return nil;
    return button;
}
static id User(UIViewController *vc,UIButton *button){
    if(!vc.viewIfLoaded.window || vc.isBeingDismissed || button!=NativeButton(vc) || button.window!=vc.viewIfLoaded.window)return nil;
    id photo=Get(vc,Header,@"profilePhotoViewForTransition",UIViewController.class,NO,NO);
    id model=Get(photo,PhotoView,@"model",UIView.class,YES,NO);
    if(!Exact(model,ViewModel) && !Exact(model,@"ProfilePhotoViewModelWithStoriesBorder"))return nil;
    id user=Get(model,ViewModel,@"source",NSObject.class,YES,NO);
    if(!Exact(user,@"VKUser") || Flag(user,@"VKUser",@"isHidden",YES))return nil;
    return user;
}
static UIViewController *Presenter(UIViewController *vc,UIButton *button){
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator ||
       [p isKindOfClass:UIAlertController.class] || button.window!=p.viewIfLoaded.window ||
       ![button isDescendantOfView:p.viewIfLoaded] || !User(vc,button))return nil;
    return p;
}
static NSURL *OriginalPhoto(id user){
    id photo=Get(user,@"VKUser",@"parsedPhoto",NSObject.class,NO,YES);
    if(!photo)photo=Get(user,@"VKUser",@"photo",NSObject.class,NO,YES);
    if(!Exact(photo,@"VKPhoto") || !AresVerifiedClassImage(object_getClass(photo),Cedar,CedarUUID))return nil;
    // A nil policy object is meaningful only after confirming the corresponding own getter.
    Method restriction=NULL,blur=NULL;
    if(AresOwnMethod(@"VKPhoto",@"restriction",@"@16@0:8",NSObject.class,&restriction)!=ARES_READY ||
       AresOwnMethod(@"VKPhoto",@"blur_mask",@"@16@0:8",NSObject.class,&blur)!=ARES_READY)return nil;
    id restrictionValue=((id(*)(id,SEL))method_getImplementation(restriction))(photo,method_getName(restriction));
    id blurValue=((id(*)(id,SEL))method_getImplementation(blur))(photo,method_getName(blur));
    if(!AresProfilePhotoEligible(YES,Flag(photo,@"VKPhoto",@"hidden",YES),
       Flag(photo,@"VKPhoto",@"isPlaceholderPhoto",YES),Flag(photo,@"VKPhoto",@"is_donut",YES),
       restrictionValue!=nil,blurValue!=nil))return nil;
    id variant=Get(photo,@"VKPhoto",@"originalVariant",NSObject.class,NO,YES);
    return AresProfileImageURL(Get(variant,@"VKImageVariant",@"src",NSObject.class,NO,YES));
}
static NSString *PlatformText(id user){
    id info=Get(user,@"VKUser",@"online_info",NSObject.class,NO,YES);
    if(!Exact(info,@"VKOnlineInfo"))return nil;
    return AresProfilePlatformText(Flag(info,@"VKOnlineInfo",@"visible",NO),Flag(info,@"VKOnlineInfo",@"isOnlineMobile",NO),Flag(info,@"VKOnlineInfo",@"isOnlineVKMe",NO));
}
static void PresentInfo(UIViewController *p,id user,BOOL onlyPlatform){
    NSMutableArray *lines=[NSMutableArray array];
    if(!onlyPlatform){
        id name=Get(user,@"VKUser",@"name",NSObject.class,NO,YES);
        if([name isKindOfClass:NSString.class] && [name length] && [name length]<=256)[lines addObject:name];
        NSString *identifier=AresProfileIdentifier(Get(user,@"VKUser",@"uid",NSObject.class,NO,YES));
        if(identifier)[lines addObject:[@"ID: " stringByAppendingString:identifier]];
    }
    if(AresHostProfileEnabled(@"ShowPlatform")){
        NSString *platform=PlatformText(user);
        if(platform)[lines addObject:[@"Платформа: " stringByAppendingString:platform]];
        else if(onlyPlatform)[lines addObject:@"Платформа не предоставлена в доступной информации."];
    }
    if(!lines.count)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:onlyPlatform?@"Платформа":@"Информация о пользователе" message:[lines componentsJoinedByString:@"\n"] preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];[p presentViewController:a animated:YES completion:nil];
}
@interface AresProfileBinding:NSObject<UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UIViewController *header;
@property(nonatomic,weak) UIButton *button;
@property(nonatomic,strong) UIMenu *originalMenu,*installedMenu;
@property(nonatomic,copy) NSString *userID;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@end
static NSArray<UIAction *> *Actions(UIViewController *vc,UIButton *button){
    id user=User(vc,button);
    if(!user)return @[];
    NSString *uid=AresProfileIdentifier(Get(user,@"VKUser",@"uid",NSObject.class,NO,YES));
    if(!uid)return @[];
    NSMutableArray *actions=[NSMutableArray array];
    __weak UIViewController *weakVC=vc;__weak UIButton *weakButton=button;
    for(NSNumber *option in @[@(Pic),@(Info),@(Platform)]){
        unsigned bit=option.unsignedIntValue;
        NSString *key=bit==Pic?@"ProfilePic":bit==Info?@"ProfileInfo":@"ShowPlatform";
        if(!AresHostProfileEnabled(key) || (bit==Platform && AresHostProfileEnabled(@"ProfileInfo")))continue;
        if(bit==Pic && !OriginalPhoto(user))continue;
        NSString *title=bit==Pic?@"Полноразмерное фото":bit==Info?@"Информация о пользователе":@"Платформа";
        UIImage *image=[UIImage systemImageNamed:bit==Pic?@"photo":bit==Info?@"info.circle":@"iphone"];
        [actions addObject:[UIAction actionWithTitle:title image:image identifier:[@"AresVK." stringByAppendingString:key] handler:^(UIAction *action){
            dispatch_async(dispatch_get_main_queue(),^{
                UIViewController *h=weakVC;UIButton *b=weakButton;
                if(!h || !b || !AresHostProfileEnabled(key))return;
                UIViewController *p=Presenter(h,b);id current=User(h,b);
                NSString *currentID=AresProfileIdentifier(Get(current,@"VKUser",@"uid",NSObject.class,NO,YES));
                if(!p || ![currentID isEqualToString:uid])return;
                if(bit==Pic){
                    NSURL *url=OriginalPhoto(current);
                    if(url)[p presentViewController:[[SFSafariViewController alloc] initWithURL:url] animated:YES completion:nil];
                }else PresentInfo(p,current,bit==Platform);
            });
        }]];
    }
    return actions;
}
@implementation AresProfileBinding
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)location{
    if(interaction!=self.interaction || !self.button.window || self.button.hidden)return nil;
    NSArray *actions=Actions(self.header,self.button);
    if(!actions.count)return nil;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        return [UIMenu menuWithTitle:@"" children:actions];
    }];
}
@end
static void Remove(UIButton *button){
    AresProfileBinding *binding=objc_getAssociatedObject(button,&BindingKey);
    if(!binding)return;
    if(binding.installedMenu && button.menu==binding.installedMenu)button.menu=binding.originalMenu;
    if(binding.interaction)[button removeInteraction:binding.interaction];
    objc_setAssociatedObject(button,&BindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[buttons removeObject:button];
}
static void Attach(UIViewController *vc){
    if(!NSThread.isMainThread || !enabled || !Exact(vc,Header) || !vc.viewIfLoaded.window)return;
    UIButton *button=NativeButton(vc);if(!button || !button.window)return;
    [headers addObject:vc];
    AresProfileBinding *old=objc_getAssociatedObject(button,&BindingKey);
    NSString *uid=AresProfileIdentifier(Get(User(vc,button),@"VKUser",@"uid",NSObject.class,NO,YES));
    if(old && old.header==vc && uid && [old.userID isEqualToString:uid] && (!old.installedMenu || old.installedMenu==button.menu))return;
    if(old)Remove(button);
    if(!uid)return;
    if(button.showsMenuAsPrimaryAction)return;
    NSArray *actions=Actions(vc,button);if(!actions.count)return;
    AresProfileBinding *binding=[AresProfileBinding new];binding.header=vc;binding.button=button;binding.userID=uid;
    if(button.menu){
        binding.originalMenu=button.menu;
        binding.installedMenu=[button.menu menuByReplacingChildren:[button.menu.children arrayByAddingObjectsFromArray:actions]];
        button.menu=binding.installedMenu;
    }else{
        for(id i in button.interactions)if([i isKindOfClass:UIContextMenuInteraction.class])return;
        binding.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:binding];[button addInteraction:binding.interaction];
    }
    objc_setAssociatedObject(button,&BindingKey,binding,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[buttons addObject:button];
}
static void Refresh(void){
    for(UIButton *b in buttons.allObjects)Remove(b);
    if(enabled)for(UIViewController *vc in headers.allObjects)Attach(vc);
}
AresState AresRequestHostProfile(NSString *key,BOOL on){
    unsigned mask=Mask(key);if(!mask)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){enabled&=~mask;Refresh();return AresRequest(Status(mask),false);}
    AresStatus s=Status(mask);if(s!=ARES_READY)return AresRequest(s,true);
    if(!layoutHook){
        Method m=NULL;s=AresOwnMethod(Header,@"viewDidLayoutSubviews",@"v16@0:8",UIViewController.class,&m);if(s!=ARES_READY)return AresRequest(s,true);
        IMP previous=method_getImplementation(m);SEL selector=method_getName(m);if(!previous)return AresRequest(ARES_INIT_FAILED,true);
        IMP hook=imp_implementationWithBlock(^void(UIViewController *vc){((void(*)(id,SEL))previous)(vc,selector);Attach(vc);});
        if(!hook)return AresRequest(ARES_INIT_FAILED,true);
        if(!AresInstallIMP(m,previous,hook)){imp_removeBlock(hook);quarantine=YES;return AresRequest(ARES_QUARANTINED,true);}
        layoutHook=hook;headers=[NSHashTable weakObjectsHashTable];buttons=[NSHashTable weakObjectsHashTable];
    }
    enabled|=mask;Refresh();return AresRequest(ARES_READY,true);
}
void AresResetHostProfile(void){if(NSThread.isMainThread){enabled=0;Refresh();}}
