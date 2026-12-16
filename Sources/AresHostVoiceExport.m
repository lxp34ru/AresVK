#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresDirectAudioDownload.h"
#include <string.h>

static NSString *const History=@"_TtC8EDFalcon31HistoryCollectionViewController";
static NSString *const Voice=@"_TtC8EDFalcon23VoiceMessageContentView";
static NSString *const ActionID=@"AresVK.DownloadVoice";
static NSString *const selectors[]={
    @"collectionView:contextMenuConfigurationForItemAtIndexPath:point:",
    @"collectionView:willDisplayContextMenuWithConfiguration:animator:",
    @"collectionView:willEndContextMenuInteractionWithConfiguration:animator:"
};
static NSString *const encodings[]={@"@48@0:8@16@24{CGPoint=dd}32",@"v40@0:8@16@24@32",@"v40@0:8@16@24@32"};
static IMP installed[3];
static BOOL enabled,quarantined;
static char contextKey,generationKey;
static NSUUID *sessionGeneration;

@interface AresVoiceExportContext : NSObject
@property(nonatomic,weak) UIViewController *owner;
@property(nonatomic,weak) UICollectionView *collection;
@property(nonatomic,weak) UICollectionViewCell *cell;
@property(nonatomic,weak) UIView *voice;
@property(nonatomic,copy) NSIndexPath *indexPath;
@property(nonatomic,copy) NSDictionary *snapshot;
@property(nonatomic,strong) NSUUID *generation,*session;
@property(nonatomic) BOOL menuEnded;
@property(nonatomic) BOOL menuDismissed,requested,dispatched;
@end
@implementation AresVoiceExportContext
@end

static BOOL Exact(id value,NSString *name){return value && object_getClass(value)==NSClassFromString(name);}
static Method BridgeMethod(void){
    Class cls=NSClassFromString(@"AresVoiceContextBridge");
    Method method=cls?class_getClassMethod(cls,NSSelectorFromString(@"contextForView:")):NULL;
    return method && !strcmp(method_getTypeEncoding(method),"@24@0:8@16")?method:NULL;
}
static AresStatus Probe(Method methods[3]){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantined)return ARES_QUARANTINED;
    for(unsigned i=0;i<3;i++){
        Method method=NULL;
        AresStatus status=AresOwnMethod(History,selectors[i],encodings[i],UIViewController.class,&method);
        if(status!=ARES_READY)return status;
        if(installed[i] && method_getImplementation(method)!=installed[i])return ARES_QUARANTINED;
        if(methods)methods[i]=method;
    }
    if(!AresVerifiedFrameworkImage(@"GWFalconCobalt.framework/GWFalconCobalt",@"393216bd3c2333ec822d4d7cc4f662ca"))return ARES_HOST_CHANGED;
    Method layout=NULL;
    AresStatus status=AresOwnMethod(Voice,@"layoutSubviews",@"v16@0:8",UIView.class,&layout);
    if(status!=ARES_READY)return status;
    return BridgeMethod()?ARES_READY:ARES_METHOD_MISSING;
}
AresStatus AresVoiceDownloadStatus(void){return Probe(NULL);}
BOOL AresVoiceDownloadEnabled(void){return enabled && Probe(NULL)==ARES_READY;}

static BOOL Visible(UIView *view){
    if(!view || !view.window.isKeyWindow || view.window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
    for(UIView *item=view;item;item=item.superview)if(item.hidden || item.alpha<=0.01)return NO;
    return YES;
}
static NSDictionary *Snapshot(UIView *voice){
    if(!Exact(voice,Voice))return nil;
    Method method=BridgeMethod();
    id result=method?((id(*)(id,SEL,id))method_getImplementation(method))(NSClassFromString(@"AresVoiceContextBridge"),method_getName(method),voice):nil;
    return [result isKindOfClass:NSDictionary.class] && [result count]==8?[result copy]:nil;
}
static NSURL *Source(NSDictionary *snapshot){
    NSURL *url=AresDirectAudioURL(snapshot[@"url"]);
    NSString *ext=url.pathExtension.lowercaseString;
    return [ext isEqualToString:@"ogg"] || [ext isEqualToString:@"opus"]?url:nil;
}
static BOOL Current(AresVoiceExportContext *context){
    if(!context || !AresVoiceDownloadEnabled() || context.session!=sessionGeneration ||
       !Exact(context.owner,History) || objc_getAssociatedObject(context.owner,&generationKey)!=context.generation)return NO;
    UICollectionView *collection=context.collection;
    UICollectionViewCell *cell=context.cell;
    UIView *voice=context.voice;
    if(!collection || !cell || !voice || collection.delegate!=(id)context.owner ||
       !Visible(voice) || !Visible(collection) || context.owner.isBeingDismissed ||
       ![collection isDescendantOfView:context.owner.viewIfLoaded] ||
       ![voice isDescendantOfView:cell] || [collection cellForItemAtIndexPath:context.indexPath]!=cell ||
       ![collection.indexPathsForVisibleItems containsObject:context.indexPath])return NO;
    return [Snapshot(voice) isEqualToDictionary:context.snapshot] && Source(context.snapshot)!=nil;
}
static UIView *FindVoice(UICollectionViewCell *cell){
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:cell];UIView *found=nil;
    for(NSUInteger i=0;i<queue.count;i++){
        UIView *view=queue[i];
        if(Exact(view,Voice) && Visible(view)){if(found)return nil;found=view;}
        if(queue.count+view.subviews.count>256)return nil;
        [queue addObjectsFromArray:view.subviews];
    }
    return found;
}
static void Bind(UIViewController *owner,UICollectionView *collection,NSIndexPath *path,UIContextMenuConfiguration *configuration){
    NSUUID *generation=NSUUID.UUID;
    objc_setAssociatedObject(owner,&generationKey,generation,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if(!configuration || !AresVoiceDownloadEnabled() || ![collection isKindOfClass:UICollectionView.class] ||
       ![path isKindOfClass:NSIndexPath.class] || path.length!=2 || !Exact(owner,History))return;
    UICollectionViewCell *cell=[collection cellForItemAtIndexPath:path];
    if(!cell)return;
    UIView *voice=FindVoice(cell);NSDictionary *snapshot=Snapshot(voice);
    if(!Source(snapshot))return;
    AresVoiceExportContext *context=[AresVoiceExportContext new];
    context.owner=owner;context.collection=collection;context.cell=cell;context.voice=voice;
    context.indexPath=path;context.snapshot=snapshot;context.generation=generation;context.session=sessionGeneration;
    if(Current(context))objc_setAssociatedObject(configuration,&contextKey,context,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
static void StartAfterDismissal(AresVoiceExportContext *context){
    if(context.dispatched)return;
    context.dispatched=YES;
    dispatch_async(dispatch_get_main_queue(),^{
        UIViewController *presenter=AresVisiblePresenter();
        if(!Current(context) || !presenter || presenter.presentedViewController || presenter.transitionCoordinator ||
           ![context.collection isDescendantOfView:presenter.viewIfLoaded])return;
        NSURL *source=Source(context.snapshot);
        BOOL started=AresStartAuthorizedAudioDownload(presenter,source,@"Голосовое сообщение",AresAudioKindVoice,^BOOL{
            return Current(context) && [Source(context.snapshot) isEqual:source];
        });
        if(!started){
            UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Сохранение голосового"
                message:@"Не удалось начать сохранение. Проверьте текущий экран и дождитесь завершения другого экспорта."
                preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];
            if(presenter.viewIfLoaded.window && !presenter.presentedViewController)[presenter presentViewController:alert animated:YES completion:nil];
        }
    });
}
static void RequestDownload(AresVoiceExportContext *context){
    if(context.requested || !Current(context))return;
    context.requested=YES;
    if(context.menuDismissed)StartAfterDismissal(context);
}
static void ExtendMenu(AresVoiceExportContext *context){
    if(context.menuEnded || !Current(context))return;
    UIContextMenuInteraction *interaction=nil;
    for(id item in context.collection.interactions)if([item isKindOfClass:UIContextMenuInteraction.class]){
        if(interaction)return;interaction=item;
    }
    if(!interaction)return;
    [interaction updateVisibleMenuWithBlock:^UIMenu *(UIMenu *menu){
        if(context.menuEnded || !Current(context))return menu;
        for(UIMenuElement *child in menu.children)
            if([child isKindOfClass:UIAction.class] && [((UIAction *)child).identifier isEqualToString:ActionID])return menu;
        UIAction *save=[UIAction actionWithTitle:@"Скачать в «Файлы»" image:[UIImage systemImageNamed:@"square.and.arrow.down"]
            identifier:ActionID handler:^(UIAction *action){RequestDownload(context);}];
        return [menu menuByReplacingChildren:[menu.children arrayByAddingObject:save]];
    }];
}
static void OffMain(void){
    dispatch_async(dispatch_get_main_queue(),^{quarantined=YES;AresRequestVoiceDownload(NO);});
}
AresState AresRequestVoiceDownload(BOOL requested){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,NO);
    Method methods[3]={NULL,NULL,NULL};AresStatus status=Probe(methods);
    if(!requested || status!=ARES_READY){
        enabled=NO;sessionGeneration=nil;AresCancelDirectAudioKind(AresAudioKindVoice);
        return AresRequest(status,NO);
    }
    if(!installed[0]){
        IMP originals[3];for(unsigned i=0;i<3;i++)originals[i]=method_getImplementation(methods[i]);
        IMP hooks[3];IMP configurationOriginal=originals[0];
        hooks[0]=imp_implementationWithBlock(^UIContextMenuConfiguration *(UIViewController *owner,UICollectionView *collection,NSIndexPath *path,CGPoint point){
            UIContextMenuConfiguration *result=((id(*)(id,SEL,id,id,CGPoint))configurationOriginal)(owner,NSSelectorFromString(selectors[0]),collection,path,point);
            if(!NSThread.isMainThread){OffMain();return result;}
            if(enabled && Exact(owner,History))Bind(owner,collection,path,result);
            return result;
        });
        for(unsigned i=1;i<3;i++){
            IMP original=originals[i];SEL selector=NSSelectorFromString(selectors[i]);BOOL ending=i==2;
            hooks[i]=imp_implementationWithBlock(^void(UIViewController *owner,UICollectionView *collection,UIContextMenuConfiguration *configuration,id<UIContextMenuInteractionAnimating> animator){
                ((void(*)(id,SEL,id,id,id))original)(owner,selector,collection,configuration,animator);
                if(!NSThread.isMainThread){OffMain();return;}
                AresVoiceExportContext *context=objc_getAssociatedObject(configuration,&contextKey);
                if(!context || context.owner!=owner || context.collection!=collection)return;
                if(ending){
                    context.menuEnded=YES;
                    void (^dismissed)(void)=^{
                        context.menuDismissed=YES;
                        if(context.requested)StartAfterDismissal(context);
                    };
                    if(animator)[animator addCompletion:dismissed];else dismissed();
                    return;
                }
                if(animator)[animator addCompletion:^{ExtendMenu(context);}];
                else dispatch_async(dispatch_get_main_queue(),^{ExtendMenu(context);});
            });
        }
        BOOL failed=NO;
        for(unsigned i=0;i<3;i++)if(!hooks[i])failed=YES;
        for(unsigned i=0;i<3 && !failed;i++){
            if(!AresInstallIMP(methods[i],originals[i],hooks[i]))failed=YES;
            else installed[i]=hooks[i];
        }
        for(unsigned i=0;i<3;i++)if(hooks[i] && installed[i]!=hooks[i])imp_removeBlock(hooks[i]);
        if(failed){quarantined=YES;return AresRequest(ARES_QUARANTINED,NO);}
    }
    if(!enabled)sessionGeneration=NSUUID.UUID;
    enabled=YES;return AresRequest(ARES_READY,YES);
}
