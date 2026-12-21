#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresDirectAudioPolicy.h"
#import "AresDirectAudioDownload.h"
#import <objc/runtime.h>

static NSString *const Controller=@"AudioActionNestedViewController";
static NSString *const Model=@"VKAudio";
static IMP layoutReplacement,downloadActionReplacement;
static BOOL buttonEnabled,buttonQuarantined;
static BOOL enabled,quarantined;
static char InteractionKey;
static NSHashTable<UIView *> *controls;
static id ObjectGetter(id target,NSString *className,NSString *selector,Class base){
    Method m=NULL;
    if(!target || ![NSStringFromClass(object_getClass(target)) isEqualToString:className] ||
       AresOwnMethod(className,selector,@"@16@0:8",base,&m)!=ARES_READY)return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static BOOL BoolGetter(id target,NSString *className,NSString *selector,Class base,BOOL fallback){
    Method m=NULL;
    if(!target || ![NSStringFromClass(object_getClass(target)) isEqualToString:className] ||
       AresOwnMethod(className,selector,@"B16@0:8",base,&m)!=ARES_READY)return fallback;
    return ((BOOL(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
AresStatus AresMusicDownloadStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantined)return ARES_QUARANTINED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    Class cls=objc_lookUpClass(Model.UTF8String);
    if(!cls)return ARES_CLASS_MISSING;
    if(!AresVerifiedClassImage(cls,@"KUCedar.framework/KUCedar",@"f98257a747f335d584bf1b90c447cb59"))return ARES_HOST_CHANGED;
    Method m=NULL;AresStatus s=AresOwnMethod(Controller,@"viewDidLoad",@"v16@0:8",UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    if(layoutReplacement && method_getImplementation(m)!=layoutReplacement)return ARES_QUARANTINED;
    for(NSString *key in @[@"audio",@"downloadButton"]){
        s=AresOwnMethod(Controller,key,@"@16@0:8",UIViewController.class,NULL);if(s!=ARES_READY)return s;
    }
    s=AresOwnMethod(Controller,@"downloadEnabled",@"B16@0:8",UIViewController.class,NULL);if(s!=ARES_READY)return s;
    for(NSString *key in @[@"url",@"title",@"performer"]){
        s=AresOwnMethod(Model,key,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    for(NSString *key in @[@"is_content_restricted",@"deleted"]){
        s=AresOwnMethod(Model,key,@"B16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    return ARES_READY;
}
BOOL AresMusicDownloadEnabled(void){return enabled && AresMusicDownloadStatus()==ARES_READY;}
static NSURL *Track(UIViewController *vc,NSString **name){
    if(!AresMusicDownloadEnabled() || !vc.viewIfLoaded.window || vc.isBeingDismissed ||
       !BoolGetter(vc,Controller,@"downloadEnabled",UIViewController.class,NO))return nil;
    id audio=ObjectGetter(vc,Controller,@"audio",UIViewController.class);
    if(BoolGetter(audio,Model,@"is_content_restricted",NSObject.class,YES) || BoolGetter(audio,Model,@"deleted",NSObject.class,YES))return nil;
    NSURL *url=AresDirectAudioURL(ObjectGetter(audio,Model,@"url",NSObject.class));
    if(!url)return nil;
    if(name){
        id title=ObjectGetter(audio,Model,@"title",NSObject.class),artist=ObjectGetter(audio,Model,@"performer",NSObject.class);
        if(![title isKindOfClass:NSString.class])title=@"Аудиозапись";
        if(![artist isKindOfClass:NSString.class])artist=@"";
        *name=[artist length]?[NSString stringWithFormat:@"%@ — %@",artist,title]:title;
    }
    return url;
}
static BOOL StartTrack(UIViewController *presenter,UIViewController *vc,NSURL *url,NSString *name){
    id native=ObjectGetter(vc,Controller,@"audio",UIViewController.class);
    if(!native || ![Track(vc,NULL) isEqual:url])return NO;
    __weak UIViewController *weakController=vc;
    __weak id weakAudio=native;
    return AresStartAuthorizedAudioDownload(presenter,url,name,AresAudioKindMusic,^BOOL{
        UIViewController *current=weakController;id audio=weakAudio;
        return current && audio && ObjectGetter(current,Controller,@"audio",UIViewController.class)==audio &&
            [Track(current,NULL) isEqual:url];
    });
}
@interface AresMusicMenuTarget:NSObject<UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UIViewController *controller;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@end
@implementation AresMusicMenuTarget
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)location{
    UIViewController *vc=self.controller;
    NSURL *initial=Track(vc,NULL);
    if(!initial || interaction!=self.interaction || ![interaction.view isKindOfClass:UIControl.class] || !interaction.view.window || interaction.view.hidden || !((UIControl *)interaction.view).enabled ||
       ObjectGetter(vc,Controller,@"downloadButton",UIViewController.class)!=interaction.view)return nil;
    __weak UIViewController *weak=vc;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        UIAction *save=[UIAction actionWithTitle:@"Скачать в «Файлы»" image:[UIImage systemImageNamed:@"arrow.down.to.line"] identifier:nil handler:^(UIAction *action){
            dispatch_async(dispatch_get_main_queue(),^{
                UIViewController *p=weak;NSString *name=nil;NSURL *url=Track(p,&name);
                if([url isEqual:initial])StartTrack(p,p,url,name);
            });
        }];
        return [UIMenu menuWithTitle:@"" children:[(suggested?:@[]) arrayByAddingObject:save]];
    }];
}
@end
static void Remove(UIView *v){
    AresMusicMenuTarget *target=objc_getAssociatedObject(v,&InteractionKey);
    if(target){[v removeInteraction:target.interaction];objc_setAssociatedObject(v,&InteractionKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
    [controls removeObject:v];
}
static void RemoveAll(void){for(UIView *v in controls.allObjects)Remove(v);}
static void Attach(UIViewController *vc){
    if(!NSThread.isMainThread || !AresMusicDownloadEnabled())return;
    id button=ObjectGetter(vc,Controller,@"downloadButton",UIViewController.class);
    if(![button isKindOfClass:UIControl.class])return;
    UIControl *control=button;
    if(!control.enabled || control.hidden)return;
    AresMusicMenuTarget *existing=objc_getAssociatedObject(control,&InteractionKey);
    if(existing && existing.controller==vc)return;
    if(existing)Remove(control);
    if([control isKindOfClass:UIButton.class] && ((UIButton *)control).menu)return;
    for(id interaction in control.interactions)if([interaction isKindOfClass:UIContextMenuInteraction.class] || [interaction isKindOfClass:UIEditMenuInteraction.class])return;
    for(UIGestureRecognizer *g in control.gestureRecognizers)if(g.enabled && [g isKindOfClass:UILongPressGestureRecognizer.class])return;
    if(!BoolGetter(vc,Controller,@"downloadEnabled",UIViewController.class,NO))return;
    AresMusicMenuTarget *target=[AresMusicMenuTarget new];target.controller=vc;
    target.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:target];
    [control addInteraction:target.interaction];objc_setAssociatedObject(control,&InteractionKey,target,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if(!controls)controls=[NSHashTable weakObjectsHashTable];[controls addObject:control];
}
AresState AresRequestMusicDownload(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){enabled=NO;buttonEnabled=NO;RemoveAll();AresCancelDirectAudioKind(AresAudioKindMusic);return AresRequest(AresMusicDownloadStatus(),false);}
    AresStatus s=AresMusicDownloadStatus();if(s!=ARES_READY)return AresRequest(s,true);
    if(!layoutReplacement){
        Method m=NULL;s=AresOwnMethod(Controller,@"viewDidLoad",@"v16@0:8",UIViewController.class,&m);
        if(s!=ARES_READY)return AresRequest(s,true);
        IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return AresRequest(ARES_INIT_FAILED,true);
        IMP replacement=imp_implementationWithBlock(^void(UIViewController *vc){((void(*)(id,SEL))original)(vc,selector);Attach(vc);});
        if(!replacement)return AresRequest(ARES_INIT_FAILED,true);
        if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);quarantined=YES;return AresRequest(ARES_QUARANTINED,true);}
        layoutReplacement=replacement;
    }
    enabled=YES;UIViewController *p=AresVisiblePresenter();
    if([NSStringFromClass(object_getClass(p)) isEqualToString:Controller])Attach(p);
    return AresRequest(ARES_READY,true);
}


// The metadata identifies onDownload as a block getter, not a button action.
// Only the exact native download block passed to executeBlock: is eligible.
// All other callbacks are forwarded unchanged and no private block is invoked directly.
AresStatus AresMusicButtonStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(buttonQuarantined)return ARES_QUARANTINED;
    AresStatus s=AresMusicDownloadStatus();if(s!=ARES_READY)return s;
    Method execute=NULL;
    s=AresOwnMethod(Controller,@"executeBlock:",@"v24@0:8@?16",UIViewController.class,&execute);
    if(s!=ARES_READY)return s;
    if(downloadActionReplacement && method_getImplementation(execute)!=downloadActionReplacement)return ARES_QUARANTINED;
    return AresOwnMethod(Controller,@"onDownload",@"@?16@0:8",UIViewController.class,NULL);
}
BOOL AresMusicButtonEnabled(void){
    return buttonEnabled && AresMusicDownloadEnabled() && AresMusicButtonStatus()==ARES_READY;
}
static BOOL IsDownloadCallback(UIViewController *vc,id callback){
    if(!callback || ![NSStringFromClass(object_getClass(vc)) isEqualToString:Controller])return NO;
    Method getter=NULL;
    if(AresOwnMethod(Controller,@"onDownload",@"@?16@0:8",UIViewController.class,&getter)!=ARES_READY)return NO;
    id native=((id(*)(id,SEL))method_getImplementation(getter))(vc,method_getName(getter));
    // A copy or wrapper with a different identity is deliberately not intercepted.
    return native && native==callback;
}
static UIViewController *DownloadPresenter(UIViewController *vc){
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || [p isKindOfClass:UIAlertController.class] || !p.viewIfLoaded.window)return nil;
    UIView *view=vc.viewIfLoaded;
    if(!view || view.window!=p.viewIfLoaded.window)return nil;
    return (p==vc || [view isDescendantOfView:p.viewIfLoaded])?p:nil;
}
AresState AresRequestMusicButton(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){buttonEnabled=NO;return AresRequest(AresMusicButtonStatus(),false);}
    AresStatus s=AresMusicButtonStatus();if(s!=ARES_READY)return AresRequest(s,true);
    if(!downloadActionReplacement){
        Method method=NULL;
        s=AresOwnMethod(Controller,@"executeBlock:",@"v24@0:8@?16",UIViewController.class,&method);
        if(s!=ARES_READY)return AresRequest(s,true);
        IMP previous=method_getImplementation(method);SEL selector=method_getName(method);
        if(!previous)return AresRequest(ARES_INIT_FAILED,true);
        IMP hook=imp_implementationWithBlock(^void(UIViewController *vc,id callback){
            if(NSThread.isMainThread && AresMusicButtonEnabled()){
                BOOL match=IsDownloadCallback(vc,callback);
                UIViewController *p=match?DownloadPresenter(vc):nil;
                NSString *name=nil;NSURL *url=p?Track(vc,&name):nil;
                if(AresShouldRouteMusicButton(YES,match,p!=nil,url!=nil) &&
                   StartTrack(p,vc,url,name))return;
            }
            ((void(*)(id,SEL,id))previous)(vc,selector,callback);
        });
        if(!hook)return AresRequest(ARES_INIT_FAILED,true);
        if(!AresInstallIMP(method,previous,hook)){
            imp_removeBlock(hook);buttonQuarantined=YES;return AresRequest(ARES_QUARANTINED,true);
        }
        downloadActionReplacement=hook;
    }
    // Enabling this subordinate option enables its parent; disabling the parent disables both.
    AresState parent=AresRequestMusicDownload(YES);
    if(!parent.enabled)return AresRequest(parent.status,false);
    buttonEnabled=YES;return AresRequest(ARES_READY,true);
}
