#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresTextPolicy.h"
#import "AresRuntime.h"
#import "AresTranslationBridge.h"
#import <Photos/Photos.h>
#import <objc/runtime.h>
#include <stdatomic.h>

static NSString *const PostView=@"_TtC14GEFrostMistral12PostTextView";
static NSString *const Main=@"VKMMainController";
static NSString *const Services=@"SuperappMenuViewController";
typedef struct { __unsafe_unretained NSString *cls,*sel,*abi; IMP hook; } Route;
static Route routes[]={
    {@"_TtC14GEFrostMistral12PostTextView",@"layoutSubviews",@"v16@0:8",NULL},
    {@"VKMMainController",@"isTabBarRedesignEnabled",@"B16@0:8",NULL},
    {@"SuperappMenuViewController",@"updateNavbarIconsWithIsAssistantEnabled:",@"v20@0:8B16",NULL}
};
static atomic_bool enabled[5],quarantined[3];
static BOOL savingPost;
static NSHashTable<UITextView *> *postViews;
static char BindingKey,AssistantStateKey;
static NSHashTable<UIViewController *> *serviceViews;
static int Kind(NSString *key){
    if([key isEqualToString:@"FeedCopy"])return 0;
    if([key isEqualToString:@"RedesignedTabs"])return 1;
    if([key isEqualToString:@"DisableMarusya"])return 2;
    if([key isEqualToString:@"FeedPostAsImage"])return 3;
    if([key isEqualToString:@"FeedTranslate"])return 4;
    return -1;
}
BOOL AresHostExtrasFeature(NSString *key){return Kind(key)>=0;}
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static AresStatus Check(int k,Method *out){
    if(k<0 || k>4)return ARES_UNIMPLEMENTED;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    int route=k>=3?0:k;
    if(atomic_load(&quarantined[route]))return ARES_QUARANTINED;
    Route *r=&routes[route];Method m=NULL;
    AresStatus s=AresOwnMethod(r->cls,r->sel,r->abi,route==0?UITextView.class:UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    if(r->hook && method_getImplementation(m)!=r->hook)return ARES_QUARANTINED;
    if(route==0){
        s=AresOwnMethod(PostView,@"text",@"@16@0:8",UITextView.class,NULL);if(s!=ARES_READY)return s;
    }
    if(k==4){s=AresChatTranslationStatus();if(s!=ARES_READY)return s;}
    if(k==3){
        s=AresOwnMethod(@"PostListTableViewCell",@"contentView",@"@16@0:8",UITableViewCell.class,NULL);
        if(s!=ARES_READY)return s;
        id reason=NSBundle.mainBundle.infoDictionary[@"NSPhotoLibraryAddUsageDescription"];
        if(![reason isKindOfClass:NSString.class] || ![reason length])return ARES_INIT_FAILED;
    }
    if(out)*out=m;return ARES_READY;
}
AresStatus AresHostExtrasStatus(NSString *key){return Check(Kind(key),NULL);}
BOOL AresHostExtrasEnabled(NSString *key){int k=Kind(key);return k>=0 && atomic_load(&enabled[k]) && Check(k,NULL)==ARES_READY;}
static BOOL VisibleTextView(UITextView *view){
    if(!NSThread.isMainThread || !Exact(view,PostView) || !view.window || view.editable || view.selectable || view.isFirstResponder ||
       view.window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return NO;
    for(UIView *v=view;v;v=v.superview)if(v.hidden || v.alpha<0.01)return NO;
    CGRect rect=[view convertRect:view.bounds toView:view.window];
    return !CGRectIsEmpty(rect) && CGRectIntersectsRect(rect,view.window.bounds);
}

static BOOL AnyPostAction(void){
    return AresHostExtrasEnabled(@"FeedCopy") || AresHostExtrasEnabled(@"FeedPostAsImage") || AresHostExtrasEnabled(@"FeedTranslate");
}
static UITableViewCell *PostCell(UITextView *view,UITableView **tableOut,NSIndexPath **indexOut){
    if(!VisibleTextView(view))return nil;
    UITableViewCell *cell=nil;UITableView *table=nil;
    for(UIView *v=view.superview;v;v=v.superview){
        if([v isKindOfClass:UITableViewCell.class]){
            if(cell || !Exact(v,@"PostListTableViewCell"))return nil;
            cell=(UITableViewCell *)v;
        }
        if([v isKindOfClass:UITableView.class]){table=(UITableView *)v;break;}
    }
    if(!cell || !table || ![view isDescendantOfView:cell.contentView])return nil;
    NSIndexPath *index=[table indexPathForCell:cell];
    if(!index || [table cellForRowAtIndexPath:index]!=cell)return nil;
    // Capture only a complete visible native cell. Never scroll hidden content into
    // existence, render a window, or disable protected/secure display behavior.
    CGRect rect=[cell convertRect:cell.bounds toView:cell.window];
    if(!CGRectContainsRect(cell.window.bounds,rect))return nil;
    for(UIView *ancestor=cell.superview;ancestor;ancestor=ancestor.superview){
        if(ancestor.hidden || ancestor.alpha<0.99)return nil;
        if(ancestor.clipsToBounds || [ancestor isKindOfClass:UIScrollView.class]){
            CGRect visible=[ancestor convertRect:ancestor.bounds toView:cell.window];
            if(!CGRectContainsRect(visible,rect))return nil;
        }
    }
    if(!AresPostImageSizeAllowed(cell.bounds.size.width,cell.bounds.size.height,cell.traitCollection.displayScale))return nil;
    if(tableOut)*tableOut=table;
    if(indexOut)*indexOut=index;
    return cell;
}
static void PostImageMessage(UIViewController *presenter,NSString *message){
    if(!presenter.viewIfLoaded.window || presenter.presentedViewController || presenter.isBeingDismissed ||
       presenter.transitionCoordinator || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Сохранить как фото" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];
    [presenter presentViewController:a animated:YES completion:nil];
}
static void SavePostImage(UITextView *view,UITableViewCell *expected,NSIndexPath *expectedIndex,NSString *snapshot){
    if(savingPost || !AresHostExtrasEnabled(@"FeedPostAsImage") || !VisibleTextView(view) ||
       !AresPostTextStillMatches(snapshot,view.text,view.editable,YES))return;
    NSIndexPath *index=nil;UITableViewCell *cell=PostCell(view,NULL,&index);
    if(!cell || cell!=expected || ![index isEqual:expectedIndex])return;
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator ||
       ![cell isDescendantOfView:p.viewIfLoaded])return;
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(status==PHAuthorizationStatusDenied || status==PHAuthorizationStatusRestricted){
        PostImageMessage(p,@"Разрешите добавление фото в системных настройках.");return;
    }
    UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];
    format.scale=cell.traitCollection.displayScale;format.opaque=NO;
    __block BOOL drawn=NO;
    UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:cell.bounds.size format:format];
    UIImage *image=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){
        drawn=[cell drawViewHierarchyInRect:(CGRect){CGPointZero,cell.bounds.size} afterScreenUpdates:NO];
    }];
    if(!drawn || !image){PostImageMessage(p,@"Не удалось получить видимое изображение записи.");return;}
    savingPost=YES;
    __weak UIViewController *weak=p;
    void (^finish)(NSString *)=^(NSString *message){
        dispatch_async(dispatch_get_main_queue(),^{savingPost=NO;PostImageMessage(weak,message);});
    };
    void (^write)(PHAuthorizationStatus)=^(PHAuthorizationStatus authorization){
        dispatch_async(dispatch_get_main_queue(),^{
            if(!AresHostExtrasEnabled(@"FeedPostAsImage") || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){
                finish(@"Сохранение отменено.");return;
            }
            if(authorization!=PHAuthorizationStatusAuthorized && authorization!=PHAuthorizationStatusLimited){
                finish(@"Нет разрешения на добавление фото.");return;
            }
            [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
                [PHAssetChangeRequest creationRequestForAssetFromImage:image];
            } completionHandler:^(BOOL success,NSError *error){
                finish(success?@"Изображение сохранено в галерею.":@"Не удалось сохранить изображение.");
            }];
        });
    };
    if(status==PHAuthorizationStatusNotDetermined)[PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:write];
    else write(status);
}
@interface AresPostCopyBinding:NSObject<UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UITextView *view;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@end
@implementation AresPostCopyBinding
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)location{
    UITextView *view=self.view;
    if(interaction!=self.interaction || !AnyPostAction() || !VisibleTextView(view))return nil;
    // Do not steal long press on a link, attachment, or other existing native action.
    if(view.attributedText.length){
        for(NSAttributedStringKey key in @[NSLinkAttributeName,NSAttachmentAttributeName]){
            __block BOOL found=NO;
            [view.attributedText enumerateAttribute:key inRange:NSMakeRange(0,view.attributedText.length) options:0 usingBlock:^(id value,NSRange range,BOOL *stop){if(value){found=YES;*stop=YES;}}];
            if(found)return nil;
        }
    }
    NSString *snapshot=AresCopyablePostText(view.text,view.editable,YES);
    if(!snapshot)return nil;
    BOOL canCopy=AresHostExtrasEnabled(@"FeedCopy");
    NSIndexPath *index=nil;
    UITableViewCell *cell=AresHostExtrasEnabled(@"FeedPostAsImage")?PostCell(view,NULL,&index):nil;
    BOOL canTranslate=AresHostExtrasEnabled(@"FeedTranslate") && AresTranslatablePostText(snapshot,YES)!=nil;
    if(!canCopy && !cell && !canTranslate)return nil;
    __weak UITextView *weak=view;
    __weak UITableViewCell *weakCell=cell;
    NSIndexPath *capturedIndex=[index copy];
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        NSMutableArray<UIMenuElement *> *items=[NSMutableArray arrayWithArray:suggested?:@[]];
        if(canCopy)[items addObject:[UIAction actionWithTitle:@"Скопировать текст" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:@"AresVK.FeedCopy" handler:^(UIAction *action){
            UITextView *current=weak;
            if(AresHostExtrasEnabled(@"FeedCopy") && VisibleTextView(current) &&
               AresPostTextStillMatches(snapshot,current.text,current.editable,YES))UIPasteboard.generalPasteboard.string=snapshot;
        }]];
        if(canTranslate)[items addObject:[UIAction actionWithTitle:@"Перевести текст" image:[UIImage systemImageNamed:@"character.bubble"] identifier:@"AresVK.TranslateText" handler:^(UIAction *action){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                UITextView *current=weak;
                if(!AresHostExtrasEnabled(@"FeedTranslate") || !VisibleTextView(current) ||
                   !AresPostTextStillMatches(snapshot,current.text,current.editable,YES))return;
                UIViewController *p=AresVisiblePresenter();
                if(!p || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator ||
                   ![current isDescendantOfView:p.viewIfLoaded])return;
                NSString *text=AresTranslatablePostText(current.text,YES);
                UIViewController *translation=text?AresMakeTranslationController(text):nil;
                if(translation)[p presentViewController:translation animated:YES completion:nil];
            });
        }]];
        if(weakCell && capturedIndex)[items addObject:[UIAction actionWithTitle:@"Сохранить как фото" image:[UIImage systemImageNamed:@"photo"] identifier:@"AresVK.FeedPostAsImage" handler:^(UIAction *action){
            // Context menu animates away before rendering. Revalidate cell and text.
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                SavePostImage(weak,weakCell,capturedIndex,snapshot);
            });
        }]];
        return [UIMenu menuWithTitle:@"" children:items];
    }];
}
@end
static void RemovePost(UITextView *view){
    AresPostCopyBinding *binding=objc_getAssociatedObject(view,&BindingKey);
    if(!binding)return;
    [view removeInteraction:binding.interaction];
    objc_setAssociatedObject(view,&BindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [postViews removeObject:view];
}
static void AttachPost(UITextView *view){
    if(!NSThread.isMainThread || !Exact(view,PostView))return;
    if(!AnyPostAction() || !VisibleTextView(view)){RemovePost(view);return;}
    if(objc_getAssociatedObject(view,&BindingKey))return;
    for(id interaction in view.interactions)if([interaction isKindOfClass:UIContextMenuInteraction.class] || [interaction isKindOfClass:UIEditMenuInteraction.class])return;
    AresPostCopyBinding *binding=[AresPostCopyBinding new];binding.view=view;
    binding.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:binding];
    [view addInteraction:binding.interaction];objc_setAssociatedObject(view,&BindingKey,binding,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [postViews addObject:view];
}
static void RestoreAssistant(void){
    Method m=NULL;
    if(Check(2,&m)!=ARES_READY || !routes[2].hook)return;
    for(UIViewController *vc in serviceViews.allObjects){
        NSNumber *native=objc_getAssociatedObject(vc,&AssistantStateKey);
        objc_setAssociatedObject(vc,&AssistantStateKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if(native && vc.viewIfLoaded.window)((void(*)(id,SEL,BOOL))method_getImplementation(m))(vc,method_getName(m),native.boolValue);
    }
    [serviceViews removeAllObjects];
}
AresState AresRequestHostExtras(NSString *key,BOOL on){
    int k=Kind(key);if(k<0)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    int route=k>=3?0:k;
    if(!on){
        atomic_store(&enabled[k],false);
        if(k==0)AresSetFeedContextActions(NO);
        if(route==0 && !AnyPostAction())for(UITextView *v in postViews.allObjects)RemovePost(v);
        if(k==2)RestoreAssistant();
        return AresRequest(Check(k,NULL),false);
    }
    Method m=NULL;AresStatus s=Check(k,&m);if(s!=ARES_READY)return AresRequest(s,true);
    if(k==4){s=AresInstallChatTranslation();if(s!=ARES_READY)return AresRequest(s,true);}
    if(!routes[route].hook){
        IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return AresRequest(ARES_INIT_FAILED,true);
        IMP replacement=NULL;
        if(route==0){
            postViews=[NSHashTable weakObjectsHashTable];
            replacement=imp_implementationWithBlock(^void(UITextView *view){
                ((void(*)(id,SEL))original)(view,selector);AttachPost(view);
            });
        }else if(k==1){
            replacement=imp_implementationWithBlock(^BOOL(id controller){
                BOOL native=((BOOL(*)(id,SEL))original)(controller,selector);
                return native || (Exact(controller,Main) && atomic_load(&enabled[1]));
            });
        }else{
            serviceViews=[NSHashTable weakObjectsHashTable];
            replacement=imp_implementationWithBlock(^void(UIViewController *vc,BOOL native){
                BOOL override=NSThread.isMainThread && Exact(vc,Services) && atomic_load(&enabled[2]);
                if(override){[serviceViews addObject:vc];objc_setAssociatedObject(vc,&AssistantStateKey,@(native),OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
                ((void(*)(id,SEL,BOOL))original)(vc,selector,override?NO:native);
            });
        }
        if(!replacement)return AresRequest(ARES_INIT_FAILED,true);
        if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);atomic_store(&quarantined[route],true);return AresRequest(ARES_QUARANTINED,true);}
        routes[route].hook=replacement;
    }
    atomic_store(&enabled[k],true);
    if(k==0)AresSetFeedContextActions(YES);
    return AresRequest(ARES_READY,true);
}
void AresResetHostExtras(void){
    for(NSString *key in @[@"FeedCopy",@"RedesignedTabs",@"DisableMarusya",@"FeedPostAsImage",@"FeedTranslate"])AresRequestHostExtras(key,NO);
}
