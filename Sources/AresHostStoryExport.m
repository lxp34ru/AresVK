#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresProfilePolicy.h"
#import "AresPhotoFilePolicy.h"
#import "AresPhotoTransfer.h"
#import <Photos/Photos.h>
#import <objc/runtime.h>

static NSString *const Controller=@"StoryFeedContextMenuViewController";
static NSString *const Story=@"VKStory";
static NSString *const Photo=@"VKPhoto";
static NSString *const Variant=@"VKImageVariant";
static NSString *const Cedar=@"KUCedar.framework/KUCedar";
static NSString *const CedarUUID=@"f98257a747f335d584bf1b90c447cb59";
static IMP layoutHook,disappearHook;
static BOOL enabled,quarantine,saving;
static char BindingKey;
static NSHashTable<UIViewController *> *bound;
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static NSArray<NSString *> *StoryRestrictions(void){
    static NSArray *keys;static dispatch_once_t once;
    dispatch_once(&once,^{keys=@[@"is_expired",@"is_deleted",@"is_promo",@"is_ads",@"is_restricted",@"is_one_time",@"is_best_friends_privacy",@"have_old_privacy",@"is_from_message",@"isReplyStoryMock",@"isNarrativeStory"];} );
    return keys;
}
static AresStatus Check(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    if(quarantine)return ARES_QUARANTINED;
    id reason=NSBundle.mainBundle.infoDictionary[@"NSPhotoLibraryAddUsageDescription"];
    if(![reason isKindOfClass:NSString.class] || ![reason length])return ARES_INIT_FAILED;
    Method layout=NULL,disappear=NULL;
    AresStatus s=AresOwnMethod(Controller,@"viewDidLayoutSubviews",@"v16@0:8",UIViewController.class,&layout);
    if(s!=ARES_READY)return s;
    s=AresOwnMethod(Controller,@"viewWillDisappear:",@"v20@0:8B16",UIViewController.class,&disappear);
    if(s!=ARES_READY)return s;
    if((layoutHook && method_getImplementation(layout)!=layoutHook) || (disappearHook && method_getImplementation(disappear)!=disappearHook))return ARES_QUARANTINED;
    for(NSString *sel in @[@"story",@"imageView"]){
        s=AresOwnMethod(Controller,sel,@"@16@0:8",UIViewController.class,NULL);if(s!=ARES_READY)return s;
    }
    Class controller=objc_lookUpClass(Controller.UTF8String);
    const char *path=controller?class_getImageName(controller):NULL;
    NSString *image=path?[NSString stringWithUTF8String:path]:nil;
    if(!image || ![image.stringByResolvingSymlinksInPath isEqualToString:NSBundle.mainBundle.executablePath.stringByResolvingSymlinksInPath])return ARES_HOST_CHANGED;
    for(NSString *cls in @[Story,Photo,Variant]){
        Class c=objc_lookUpClass(cls.UTF8String);
        if(!c)return ARES_CLASS_MISSING;
        if(!AresVerifiedClassImage(c,Cedar,CedarUUID))return ARES_HOST_CHANGED;
    }
    for(NSString *sel in [StoryRestrictions() arrayByAddingObject:@"can_see"]){
        s=AresOwnMethod(Story,sel,@"B16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    for(NSString *sel in @[@"photo",@"video"]){
        s=AresOwnMethod(Story,sel,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    for(NSString *sel in @[@"can_edit",@"hidden",@"isPlaceholderPhoto",@"isGif",@"is_donut"]){
        s=AresOwnMethod(Photo,sel,@"B16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    for(NSString *sel in @[@"restriction",@"blur_mask",@"originalVariant"]){
        s=AresOwnMethod(Photo,sel,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    return AresOwnMethod(Variant,@"src",@"@16@0:8",NSObject.class,NULL);
}
AresStatus AresStoryExportStatus(void){return Check();}
BOOL AresStoryExportEnabled(void){return NSThread.isMainThread && enabled && Check()==ARES_READY;}
static id Get(id target,NSString *name,NSString *selector,Class base){
    if(!Exact(target,name))return nil;
    Method m=NULL;if(AresOwnMethod(name,selector,@"@16@0:8",base,&m)!=ARES_READY)return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static BOOL Flag(id target,NSString *name,NSString *selector,BOOL fallback){
    if(!Exact(target,name))return fallback;
    Method m=NULL;if(AresOwnMethod(name,selector,@"B16@0:8",NSObject.class,&m)!=ARES_READY)return fallback;
    return ((BOOL(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
@interface AresStorySnapshot:NSObject
@property(nonatomic,weak) UIViewController *controller;
@property(nonatomic,weak) UIImageView *view;
@property(nonatomic,weak) id story,photo;
@property(nonatomic,weak) UIImage *image;
@property(nonatomic,copy) NSURL *url;
@end
@implementation AresStorySnapshot
@end
static AresStorySnapshot *Snapshot(UIViewController *controller){
    if(!Exact(controller,Controller) || !AresStoryExportEnabled() ||
       !controller.viewIfLoaded.window || controller.isBeingDismissed ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return nil;
    id story=Get(controller,Controller,@"story",UIViewController.class);
    if(!Exact(story,Story))return nil;
    id photo=Get(story,Story,@"photo",NSObject.class);
    if(!Exact(photo,Photo))return nil;
    unsigned flags=0;
    for(NSString *selector in StoryRestrictions())if(Flag(story,Story,selector,YES)){flags=1;break;}
    if(!AresStoryPhotoPolicy(Flag(story,Story,@"can_see",NO),Flag(photo,Photo,@"can_edit",NO),YES,
            Get(story,Story,@"video",NSObject.class)!=nil,flags))return nil;
    if(Flag(photo,Photo,@"isGif",YES) || !AresProfilePhotoEligible(YES,Flag(photo,Photo,@"hidden",YES),
       Flag(photo,Photo,@"isPlaceholderPhoto",YES),Flag(photo,Photo,@"is_donut",YES),
       Get(photo,Photo,@"restriction",NSObject.class)!=nil,Get(photo,Photo,@"blur_mask",NSObject.class)!=nil))return nil;
    id variant=Get(photo,Photo,@"originalVariant",NSObject.class);
    NSURL *url=AresProfileImageURL(Get(variant,Variant,@"src",NSObject.class));
    if(!url)return nil;
    id v=Get(controller,Controller,@"imageView",UIViewController.class);
    if(![v isKindOfClass:UIImageView.class])return nil;
    UIImageView *view=v;
    if(!view.userInteractionEnabled || !view.window || ![view isDescendantOfView:controller.viewIfLoaded] ||
       view.window.windowScene.activationState!=UISceneActivationStateForegroundActive)return nil;
    CGRect rect=[view convertRect:view.bounds toView:view.window];
    if(CGRectIsEmpty(rect)||!CGRectContainsRect(view.window.bounds,rect))return nil;
    for(UIView *ancestor=view;ancestor;ancestor=ancestor.superview){
        if(ancestor.hidden || ancestor.alpha<0.99)return nil;
        if((ancestor.clipsToBounds || [ancestor isKindOfClass:UIScrollView.class]) &&
            !CGRectContainsRect([ancestor convertRect:ancestor.bounds toView:view.window],rect))return nil;
    }
    UIImage *image=view.image;
    if(!image.CGImage || image.images.count || !AresPhotoDimensionsAllowed(CGImageGetWidth(image.CGImage),CGImageGetHeight(image.CGImage)))return nil;
    AresStorySnapshot *s=[AresStorySnapshot new];s.controller=controller;s.view=view;s.story=story;s.photo=photo;s.image=image;s.url=url;
    return s;
}
static BOOL Matches(AresStorySnapshot *s){
    if(!s.controller || !s.view || !s.story || !s.photo || !s.image)return NO;
    AresStorySnapshot *now=Snapshot(s.controller);
    return now && now.view==s.view && now.story==s.story && now.photo==s.photo && now.image==s.image && [now.url isEqual:s.url];
}
static void Result(UIViewController *p,NSString *message){
    if(!p.viewIfLoaded.window || p.presentedViewController || p.isBeingDismissed ||
       p.transitionCoordinator || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Скачать историю" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];
    [p presentViewController:a animated:YES completion:nil];
}
static void Save(AresStorySnapshot *s){
    if(saving || !Matches(s))return;
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator ||
       ![s.view isDescendantOfView:p.viewIfLoaded])return;
    saving=YES;__weak UIViewController *wp=p;
    void (^finish)(NSString *)=^(NSString *message){dispatch_async(dispatch_get_main_queue(),^{saving=NO;Result(wp,message);});};
    void (^write)(PHAuthorizationStatus)=^(PHAuthorizationStatus status){
        dispatch_async(dispatch_get_main_queue(),^{
            if(status!=PHAuthorizationStatusAuthorized && status!=PHAuthorizationStatusLimited){finish(@"Нет разрешения на добавление фото.");return;}
            if(!Matches(s)){finish(@"История изменилась.");return;}
            if(!AresStartPhotoTransfer(wp,s.url,^BOOL{return Matches(s);},finish))
                finish(@"Не удалось начать загрузку истории.");
        });
    };
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(status==PHAuthorizationStatusNotDetermined)[PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:write];else write(status);
}
@interface AresStoryExportBinding:NSObject<UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UIViewController *controller;
@property(nonatomic,weak) UIImageView *view;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@end
@implementation AresStoryExportBinding
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)point{
    AresStorySnapshot *snapshot=Snapshot(self.controller);
    if(!snapshot || snapshot.view!=self.view || self.interaction!=interaction)return nil;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        UIAction *a=[UIAction actionWithTitle:@"Скачать историю" image:[UIImage systemImageNamed:@"arrow.down.to.line"] identifier:@"AresVK.DownloadStory" handler:^(UIAction *action){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{Save(snapshot);});
        }];
        return [UIMenu menuWithTitle:@"" children:[(suggested?:@[]) arrayByAddingObject:a]];
    }];
}
@end
static void Remove(UIViewController *controller){
    AresStoryExportBinding *b=objc_getAssociatedObject(controller,&BindingKey);if(!b)return;
    [b.view removeInteraction:b.interaction];objc_setAssociatedObject(controller,&BindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[bound removeObject:controller];
}
static void Attach(UIViewController *controller){
    if(!NSThread.isMainThread || !Exact(controller,Controller))return;
    AresStorySnapshot *s=Snapshot(controller);
    AresStoryExportBinding *old=objc_getAssociatedObject(controller,&BindingKey);
    if(old && (!s || old.view!=s.view)){Remove(controller);old=nil;}
    if(!s || old)return;
    for(UIView *v=s.view;v;v=v.superview){
        for(id i in v.interactions)if([i isKindOfClass:UIContextMenuInteraction.class] || [i isKindOfClass:UIEditMenuInteraction.class])return;
        for(UIGestureRecognizer *g in v.gestureRecognizers)if(g.enabled && [g isKindOfClass:UILongPressGestureRecognizer.class])return;
        if(v==controller.viewIfLoaded)break;
    }
    AresStoryExportBinding *b=[AresStoryExportBinding new];b.controller=controller;b.view=s.view;
    b.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:b];[s.view addInteraction:b.interaction];
    objc_setAssociatedObject(controller,&BindingKey,b,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[bound addObject:controller];
}
static AresStatus Install(BOOL disappear){
    Method m=NULL;AresStatus s=AresOwnMethod(Controller,disappear?@"viewWillDisappear:":@"viewDidLayoutSubviews",disappear?@"v20@0:8B16":@"v16@0:8",UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    IMP *slot=disappear?&disappearHook:&layoutHook;
    if(*slot)return method_getImplementation(m)==*slot?ARES_READY:ARES_QUARANTINED;
    IMP previous=method_getImplementation(m);SEL cmd=method_getName(m);if(!previous)return ARES_INIT_FAILED;
    IMP replacement=disappear?imp_implementationWithBlock(^void(UIViewController *vc,BOOL animated){
        if(NSThread.isMainThread && Exact(vc,Controller))Remove(vc);
        ((void(*)(id,SEL,BOOL))previous)(vc,cmd,animated);
    }):imp_implementationWithBlock(^void(UIViewController *vc){
        ((void(*)(id,SEL))previous)(vc,cmd);Attach(vc);
    });
    if(!replacement)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,previous,replacement)){imp_removeBlock(replacement);return ARES_QUARANTINED;}
    *slot=replacement;return ARES_READY;
}
AresState AresRequestStoryExport(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){enabled=NO;for(UIViewController *c in bound.allObjects)Remove(c);AresCancelIneligiblePhotoTransfer();return AresRequest(Check(),false);}
    AresStatus s=Check();if(s!=ARES_READY)return AresRequest(s,true);
    if(!bound)bound=[NSHashTable weakObjectsHashTable];
    s=Install(YES);if(s==ARES_READY)s=Install(NO);
    if(s!=ARES_READY){enabled=NO;quarantine=YES;return AresRequest(s,true);}
    enabled=YES;return AresRequest(ARES_READY,true);
}
