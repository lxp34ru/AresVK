#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresVideoFilePolicy.h"
#import "AresVideoPhotosExport.h"

static NSString *const Actions=@"VideoPlayerActionsView";
static NSString *const LoadButton=@"VKVideoLoadStatusButtonNew";
static NSString *const Video=@"_TtC7KUCedar7VKVideo";
static NSString *const Download=@"VKVideoDownload";
static NSString *const Cedar=@"KUCedar.framework/KUCedar";
static NSString *const CedarUUID=@"f98257a747f335d584bf1b90c447cb59";
static IMP installed;
static BOOL enabled[2],quarantined;
static char bindingKey;
static NSHashTable<UIView *> *owners;

static int Kind(NSString *key){
    if([key isEqualToString:@"VideoDownload"])return 0;
    if([key isEqualToString:@"ClipsDownload"])return 1;
    return -1;
}
BOOL AresHostVideoExportFeature(NSString *key){return Kind(key)>=0;}
static BOOL Exact(id object,NSString *name){return object && object_getClass(object)==NSClassFromString(name);}
static Method Own(NSString *name,NSString *selector,NSString *abi,Class base){
    Method method=NULL;
    return AresOwnMethod(name,selector,abi,base,&method)==ARES_READY?method:NULL;
}
static id Get(id object,NSString *name,NSString *selector,Class base){
    if(!Exact(object,name))return nil;
    Method method=Own(name,selector,@"@16@0:8",base);
    return method?((id(*)(id,SEL))method_getImplementation(method))(object,method_getName(method)):nil;
}
static BOOL Flag(id object,NSString *name,NSString *selector,Class base,BOOL fallback){
    if(!Exact(object,name))return fallback;
    Method method=Own(name,selector,@"B16@0:8",base);
    return method?((BOOL(*)(id,SEL))method_getImplementation(method))(object,method_getName(method)):fallback;
}
static AresStatus Probe(Method *out){
    if(quarantined)return ARES_QUARANTINED;
    Method layout=NULL;
    AresStatus status=AresOwnMethod(Actions,@"layoutSubviews",@"v16@0:8",UIView.class,&layout);
    if(status!=ARES_READY)return status;
    if(installed && method_getImplementation(layout)!=installed)return ARES_QUARANTINED;
    for(NSString *name in @[Video,Download])
        if(!AresVerifiedClassImage(NSClassFromString(name),Cedar,CedarUUID))return ARES_HOST_CHANGED;
    if(!Own(Actions,@"loadButton",@"@16@0:8",UIView.class) ||
       !Own(Actions,@"loadVisibility",@"B16@0:8",UIView.class) ||
       !Own(LoadButton,@"containedVideoObject",@"@16@0:8",UIView.class) ||
       !Own(@"VKVideoPlayerItem",@"video",@"@16@0:8",NSObject.class) ||
       !Own(Download,@"canDownloadToDevice",@"B16@0:8",NSObject.class))return ARES_METHOD_MISSING;
    for(NSString *selector in @[@"download",@"files",@"restriction"])
        if(!Own(Video,selector,@"@16@0:8",NSObject.class))return ARES_METHOD_MISSING;
    for(NSString *selector in @[@"canPlay",@"content_restricted",@"isRestrictedDonutVideo",@"isLive",
                                @"processing",@"converting",@"isAds",@"isClipsAds",@"isStory",@"isClip",
                                @"isInteractive",@"isInteractiveVideoChapter",@"hasMP4File"])
        if(!Own(Video,selector,@"B16@0:8",NSObject.class))return ARES_METHOD_MISSING;
    if(out)*out=layout;
    return ARES_READY;
}
AresStatus AresHostVideoExportStatus(NSString *key){return Kind(key)<0?ARES_UNIMPLEMENTED:Probe(NULL);}
BOOL AresHostVideoExportEnabled(NSString *key){
    int kind=Kind(key);
    return kind>=0 && enabled[kind] && Probe(NULL)==ARES_READY;
}

static id CurrentVideo(UIView *actions,UIView *button){
    UIWindow *window=actions.window;
    if(!Exact(actions,Actions) || !Exact(button,LoadButton) || !window.isKeyWindow ||
       window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || button.window!=window ||
       ![button isDescendantOfView:actions] || Get(actions,Actions,@"loadButton",UIView.class)!=button ||
       !Flag(actions,Actions,@"loadVisibility",UIView.class,NO))return nil;
    for(UIView *view=button;view;view=view.superview)if(view.hidden || view.alpha<=0.01)return nil;
    id model=Get(button,LoadButton,@"containedVideoObject",UIView.class);
    if(Exact(model,@"VKVideoPlayerItem"))model=Get(model,@"VKVideoPlayerItem",@"video",NSObject.class);
    return Exact(model,Video)?model:nil;
}
static NSURL *AuthorizedSource(id video){
    if(!Exact(video,Video) || Get(video,Video,@"restriction",NSObject.class) ||
       !Flag(video,Video,@"canPlay",NSObject.class,NO) || !Flag(video,Video,@"hasMP4File",NSObject.class,NO))return nil;
    for(NSString *selector in @[@"content_restricted",@"isRestrictedDonutVideo",@"isLive",@"processing",
                                @"converting",@"isAds",@"isClipsAds",@"isStory"])
        if(Flag(video,Video,selector,NSObject.class,YES))return nil;
    BOOL chapter=Flag(video,Video,@"isInteractiveVideoChapter",NSObject.class,NO);
    if(Flag(video,Video,@"isInteractive",NSObject.class,YES) && !chapter)return nil;
    id download=Get(video,Video,@"download",NSObject.class);
    if(!Flag(download,Download,@"canDownloadToDevice",NSObject.class,NO))return nil;
    return AresDirectVideoSourceFromFiles(Get(video,Video,@"files",NSObject.class));
}

@interface AresVideoExportBinding : NSObject <UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UIView *owner,*button;
@property(nonatomic,weak) id video;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
- (NSURL *)source;
@end
static __weak AresVideoExportBinding *activeBinding;
static void Message(UIViewController *presenter,NSString *text){
    if(!text.length || !presenter.viewIfLoaded.window || presenter.presentedViewController || presenter.isBeingDismissed)return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Сохранение видео" message:text preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}
@implementation AresVideoExportBinding
- (NSURL *)source{
    if(!NSThread.isMainThread || Probe(NULL)!=ARES_READY ||
       objc_getAssociatedObject(self.owner,&bindingKey)!=self || CurrentVideo(self.owner,self.button)!=self.video)return nil;
    BOOL clip=Flag(self.video,Video,@"isClip",NSObject.class,NO);
    return enabled[clip?1:0]?AuthorizedSource(self.video):nil;
}
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction
                         configurationForMenuAtLocation:(CGPoint)location{
    NSURL *source=self.source;
    if(interaction!=self.interaction || !source)return nil;
    for(UIView *view=self.button;view;view=view.superview)
        for(id other in view.interactions)
            if(other!=interaction && [other isKindOfClass:UIContextMenuInteraction.class])return nil;
    BOOL clip=Flag(self.video,Video,@"isClip",NSObject.class,NO);
    BOOL chapter=Flag(self.video,Video,@"isInteractiveVideoChapter",NSObject.class,NO);
    NSString *key=clip?@"DownloadClip":chapter?@"DownloadChapter":@"DownloadVideo";
    NSString *title=clip?@"Скачать клип":chapter?@"Скачать эпизод":@"Скачать видео";
    __weak AresVideoExportBinding *weak=self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        UIAction *save=[UIAction actionWithTitle:title image:[UIImage systemImageNamed:@"square.and.arrow.down"]
            identifier:[@"AresVK." stringByAppendingString:key] handler:^(UIAction *action){
                dispatch_async(dispatch_get_main_queue(),^{
                    AresVideoExportBinding *binding=weak;
                    UIViewController *presenter=AresVisiblePresenter();
                    if(!binding || ![binding.source isEqual:source] || !presenter || presenter.presentedViewController ||
                       presenter.transitionCoordinator || ![binding.owner isDescendantOfView:presenter.viewIfLoaded])return;
                    __weak UIViewController *weakPresenter=presenter;
                    BOOL started=AresStartAuthorizedVideoDownload(presenter,source,^BOOL{
                        return [weak.source isEqual:source];
                    },^(BOOL saved,NSString *error){
                        if(activeBinding==weak)activeBinding=nil;
                        Message(weakPresenter,saved?@"Видео сохранено в «Фото».":error);
                    });
                    if(started)activeBinding=binding;
                    else Message(presenter,@"Не удалось начать сохранение. Проверьте текущий экран и дождитесь завершения другого экспорта.");
                });
            }];
        return [UIMenu menuWithTitle:@"" children:[(suggested?:@[]) arrayByAddingObject:save]];
    }];
}
@end

static void Remove(UIView *owner){
    AresVideoExportBinding *binding=objc_getAssociatedObject(owner,&bindingKey);
    if(!binding)return;
    [binding.button removeInteraction:binding.interaction];
    objc_setAssociatedObject(owner,&bindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [owners removeObject:owner];
}
static void Refresh(UIView *owner){
    UIView *button=Get(owner,Actions,@"loadButton",UIView.class);
    id video=CurrentVideo(owner,button);
    BOOL clip=Flag(video,Video,@"isClip",NSObject.class,NO);
    AresVideoExportBinding *binding=objc_getAssociatedObject(owner,&bindingKey);
    BOOL eligible=video && enabled[clip?1:0] && Probe(NULL)==ARES_READY && AuthorizedSource(video);
    if(binding && eligible && binding.button==button && binding.video==video)return;
    Remove(owner);
    if(!eligible)return;
    if([button isKindOfClass:UIButton.class] && ((UIButton *)button).menu)return;
    for(UIView *view=button;view;view=view.superview){
        for(id interaction in view.interactions)if([interaction isKindOfClass:UIContextMenuInteraction.class])return;
        for(UIGestureRecognizer *gesture in view.gestureRecognizers)
            if(gesture.enabled && [gesture isKindOfClass:UILongPressGestureRecognizer.class])return;
    }
    binding=[AresVideoExportBinding new];binding.owner=owner;binding.button=button;binding.video=video;
    binding.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:binding];
    objc_setAssociatedObject(owner,&bindingKey,binding,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [button addInteraction:binding.interaction];[owners addObject:owner];
}
AresState AresRequestHostVideoExport(NSString *key,BOOL requested){
    int kind=Kind(key);
    if(kind<0)return AresRequest(ARES_UNIMPLEMENTED,requested);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,requested);
    Method layout=NULL;AresStatus status=Probe(&layout);
    if(!requested || status!=ARES_READY){
        enabled[kind]=NO;
        if(activeBinding && !activeBinding.source)AresCancelAuthorizedVideoPhotosExport();
        for(UIView *view in owners.allObjects){Remove(view);[view setNeedsLayout];}
        return AresRequest(status,NO);
    }
    if(!installed){
        IMP original=method_getImplementation(layout);SEL selector=method_getName(layout);
        if(!original)return AresRequest(ARES_INIT_FAILED,NO);
        IMP hook=imp_implementationWithBlock(^void(UIView *view){
            ((void(*)(id,SEL))original)(view,selector);
            if(!NSThread.isMainThread){
                dispatch_async(dispatch_get_main_queue(),^{
                    quarantined=YES;AresResetHostVideoExport();
                });
                return;
            }
            if(Exact(view,Actions))Refresh(view);
        });
        if(!hook)return AresRequest(ARES_INIT_FAILED,NO);
        if(!AresInstallIMP(layout,original,hook)){imp_removeBlock(hook);return AresRequest(ARES_QUARANTINED,NO);}
        installed=hook;owners=[NSHashTable weakObjectsHashTable];
    }
    enabled[kind]=YES;
    return AresRequest(ARES_READY,YES);
}
void AresResetHostVideoExport(void){
    enabled[0]=enabled[1]=NO;
    if(activeBinding)AresCancelAuthorizedVideoPhotosExport();
    for(UIView *view in owners.allObjects)Remove(view);
}
