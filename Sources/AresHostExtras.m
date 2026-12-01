#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresTextPolicy.h"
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
static atomic_bool enabled[3],quarantined[3];
static NSHashTable<UITextView *> *postViews;
static char BindingKey,AssistantStateKey;
static NSHashTable<UIViewController *> *serviceViews;
static int Kind(NSString *key){
    if([key isEqualToString:@"FeedCopy"])return 0;
    if([key isEqualToString:@"RedesignedTabs"])return 1;
    if([key isEqualToString:@"DisableMarusya"])return 2;
    return -1;
}
BOOL AresHostExtrasFeature(NSString *key){return Kind(key)>=0;}
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static AresStatus Check(int k,Method *out){
    if(k<0 || k>2)return ARES_UNIMPLEMENTED;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(atomic_load(&quarantined[k]))return ARES_QUARANTINED;
    Route *r=&routes[k];Method m=NULL;
    AresStatus s=AresOwnMethod(r->cls,r->sel,r->abi,k==0?UITextView.class:UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    if(r->hook && method_getImplementation(m)!=r->hook)return ARES_QUARANTINED;
    if(k==0){
        s=AresOwnMethod(PostView,@"text",@"@16@0:8",UITextView.class,NULL);if(s!=ARES_READY)return s;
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
@interface AresPostCopyBinding:NSObject<UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UITextView *view;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@end
@implementation AresPostCopyBinding
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)location{
    UITextView *view=self.view;
    if(interaction!=self.interaction || !AresHostExtrasEnabled(@"FeedCopy") || !VisibleTextView(view))return nil;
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
    __weak UITextView *weak=view;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        UIAction *copy=[UIAction actionWithTitle:@"Скопировать текст" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:@"AresVK.FeedCopy" handler:^(UIAction *action){
            UITextView *current=weak;
            if(AresHostExtrasEnabled(@"FeedCopy") && VisibleTextView(current) &&
               AresPostTextStillMatches(snapshot,current.text,current.editable,YES))UIPasteboard.generalPasteboard.string=snapshot;
        }];
        return [UIMenu menuWithTitle:@"" children:[(suggested?:@[]) arrayByAddingObject:copy]];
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
    if(!AresHostExtrasEnabled(@"FeedCopy") || !VisibleTextView(view)){RemovePost(view);return;}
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
    if(!on){
        atomic_store(&enabled[k],false);
        if(k==0)for(UITextView *v in postViews.allObjects)RemovePost(v);
        if(k==2)RestoreAssistant();
        return AresRequest(Check(k,NULL),false);
    }
    Method m=NULL;AresStatus s=Check(k,&m);if(s!=ARES_READY)return AresRequest(s,true);
    if(!routes[k].hook){
        IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return AresRequest(ARES_INIT_FAILED,true);
        IMP replacement=NULL;
        if(k==0){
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
        if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);atomic_store(&quarantined[k],true);return AresRequest(ARES_QUARANTINED,true);}
        routes[k].hook=replacement;
    }
    atomic_store(&enabled[k],true);return AresRequest(ARES_READY,true);
}
void AresResetHostExtras(void){
    for(NSString *key in @[@"FeedCopy",@"RedesignedTabs",@"DisableMarusya"])AresRequestHostExtras(key,NO);
}
