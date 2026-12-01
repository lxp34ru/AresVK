#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresTextPolicy.h"
#import <objc/runtime.h>
static NSString *const Repost=@"_TtC15NAGarnetRedwood14RepostTextView";
static NSString *const RepostContainer=@"_TtC15NAGarnetRedwood20RepostAttachmentView";
static NSString *const Label=@"TextKitLabel";
static NSString *const Article=@"_TtC21POWillowSaffronBeacon24PrimaryArticleLegacyView";
static NSString *const Framework=@"CMGarnet.framework/CMGarnet";
static NSString *const UUID=@"bdc065a8e69b3190b7ca2df141339475";
static Method repostText,fade,articleTap;
static IMP hooks[2],articleOriginal;
static NSHashTable<UIView *> *bound;
static BOOL enabled;
static char BindingKey;
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static BOOL Active(void){
    return NSThread.isMainThread && enabled && AresHostExtrasEnabled(@"FeedCopy") &&
           UIApplication.sharedApplication.applicationState==UIApplicationStateActive;
}
static UITableViewCell *VisibleCell(UIView *view,NSIndexPath **indexOut){
    if(!view || !view.window || !view.userInteractionEnabled ||
       view.window.windowScene.activationState!=UISceneActivationStateForegroundActive)return nil;
    UITableViewCell *cell=nil;
    UITableView *table=nil;
    CGRect rect=[view convertRect:view.bounds toView:view.window];
    if(CGRectIsEmpty(rect)||!CGRectIntersectsRect(rect,view.window.bounds))return nil;
    for(UIView *v=view;v;v=v.superview){
        if(v.hidden || v.alpha<0.99)return nil;
        if(v.clipsToBounds || [v isKindOfClass:UIScrollView.class]){
            if(!CGRectContainsRect([v convertRect:v.bounds toView:view.window],rect))return nil;
        }
        if([v isKindOfClass:UITableViewCell.class]){
            if(cell || !Exact(v,@"PostListTableViewCell"))return nil;
            cell=(UITableViewCell *)v;
        }
        if([v isKindOfClass:UITableView.class]){table=(UITableView *)v;break;}
    }
    NSIndexPath *index=cell && table?[table indexPathForCell:cell]:nil;
    if(!index || [table cellForRowAtIndexPath:index]!=cell || ![view isDescendantOfView:cell.contentView])return nil;
    if(indexOut)*indexOut=index;return cell;
}
static BOOL HasNativeLongPress(UIView *view,UIView *boundary){
    for(UIView *v=view;v;v=v.superview){
        for(id i in v.interactions)if([i isKindOfClass:UIContextMenuInteraction.class] || [i isKindOfClass:UIEditMenuInteraction.class])return YES;
        for(UIGestureRecognizer *g in v.gestureRecognizers)if(g.enabled && [g isKindOfClass:UILongPressGestureRecognizer.class])return YES;
        if(v==boundary)break;
    }
    return NO;
}
static NSString *RepostText(UIView *view){
    if(!Exact(view,Repost)||!repostText||!fade)return nil;
    Class label=objc_lookUpClass(Label.UTF8String);
    if(!label || !AresVerifiedClassImage(label,Framework,UUID))return nil;
    if(class_getInstanceMethod(object_getClass(view),method_getName(repostText))!=repostText ||
       class_getInstanceMethod(object_getClass(view),method_getName(fade))!=fade)return nil;
    id gradient=((id(*)(id,SEL))method_getImplementation(fade))(view,method_getName(fade));
    // Do not export the full underlying model when the native label uses an expand fade.
    if(gradient)return nil;
    id value=((id(*)(id,SEL))method_getImplementation(repostText))(view,method_getName(repostText));
    return AresRepostCopyText(value,NO,YES);
}
static NSString *ArticleIdentity(UIView *view){
    if(!Exact(view,Article))return nil;
    // A native visible label is used only to detect changes, never as the article URL.
    id label=view.accessibilityLabel;
    return AresCopyablePostText(label,NO,YES);
}
@interface AresFeedContextBinding:NSObject<UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UIView *view;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@property(nonatomic) BOOL article;
@end
@implementation AresFeedContextBinding
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)point{
    UIView *view=self.view;
    if(!Active() || interaction!=self.interaction)return nil;
    NSIndexPath *index=nil;UITableViewCell *cell=VisibleCell(view,&index);
    NSString *snapshot=self.article?ArticleIdentity(view):RepostText(view);
    if(!cell || !snapshot.length)return nil;
    BOOL article=self.article;
    __weak UIView *wv=view;__weak UITableViewCell *wc=cell;
    NSIndexPath *captured=[index copy];
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        UIAction *a=[UIAction actionWithTitle:article?@"Открыть статью":@"Скопировать текст репоста"
            image:[UIImage systemImageNamed:article?@"doc.text":@"doc.on.doc"] identifier:article?@"AresVK.OpenArticle":@"AresVK.CopyRepostsText" handler:^(UIAction *action){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
                UIView *current=wv;UITableViewCell *old=wc;NSIndexPath *now=nil;
                if(!Active() || !old || VisibleCell(current,&now)!=old || ![now isEqual:captured])return;
                NSString *value=article?ArticleIdentity(current):RepostText(current);
                if(!AresPostTextStillMatches(snapshot,value,NO,YES))return;
                if(!article){UIPasteboard.generalPasteboard.string=value;return;}
                UIViewController *p=AresVisiblePresenter();
                if(!p || p.presentedViewController || p.transitionCoordinator || p.isBeingDismissed ||
                   ![current isDescendantOfView:p.viewIfLoaded] || !articleTap || method_getImplementation(articleTap)!=articleOriginal)return;
                // Same stock user action as tapping the visible card. No new URL,
                // forced online state, authentication or access-control change.
                ((void(*)(id,SEL))articleOriginal)(current,method_getName(articleTap));
            });
        }];
        return [UIMenu menuWithTitle:@"" children:[(suggested?:@[]) arrayByAddingObject:a]];
    }];
}
@end
static void Remove(UIView *view){
    AresFeedContextBinding *b=objc_getAssociatedObject(view,&BindingKey);
    if(!b)return;
    [view removeInteraction:b.interaction];
    objc_setAssociatedObject(view,&BindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [bound removeObject:view];
}
static void Attach(UIView *view,BOOL article){
    if(!NSThread.isMainThread)return;
    if(!Active()){Remove(view);return;}
    UITableViewCell *cell=VisibleCell(view,NULL);
    if(!cell || !(article?ArticleIdentity(view):RepostText(view))){Remove(view);return;}
    if(objc_getAssociatedObject(view,&BindingKey))return;
    if(HasNativeLongPress(view,cell))return;
    AresFeedContextBinding *b=[AresFeedContextBinding new];b.view=view;b.article=article;
    b.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:b];
    [view addInteraction:b.interaction];
    objc_setAssociatedObject(view,&BindingKey,b,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [bound addObject:view];
}
static void ScanRepost(UIView *container){
    if(!NSThread.isMainThread || !Exact(container,RepostContainer) || !Active())return;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:container];
    UIView *match=nil;
    for(NSUInteger i=0;i<queue.count;i++){
        UIView *v=queue[i];
        if(v!=container && Exact(v,RepostContainer))continue;
        if(Exact(v,Repost)){
            if(match)return;match=v;continue;
        }
        if(queue.count+v.subviews.count>96)return;
        [queue addObjectsFromArray:v.subviews];
    }
    if(match)Attach(match,NO);
}
static AresStatus Install(BOOL article){
    NSString *name=article?Article:RepostContainer;
    Method m=NULL;AresStatus s=AresOwnMethod(name,@"layoutSubviews",@"v16@0:8",UIView.class,&m);
    if(s!=ARES_READY)return s;
    unsigned k=article?1:0;
    if(hooks[k])return method_getImplementation(m)==hooks[k]?ARES_READY:ARES_QUARANTINED;
    if(article){
        s=AresOwnMethod(Article,@"handleTap",@"v16@0:8",UIView.class,&articleTap);
        if(s!=ARES_READY)return s;
        articleOriginal=method_getImplementation(articleTap);
        if(!articleOriginal)return ARES_INIT_FAILED;
    }else{
        Class label=objc_lookUpClass(Label.UTF8String),repost=objc_lookUpClass(Repost.UTF8String);
        if(!label || !repost)return ARES_CLASS_MISSING;
        if(class_getSuperclass(repost)!=label || !AresVerifiedClassImage(label,Framework,UUID))return ARES_HOST_CHANGED;
        s=AresOwnMethod(Label,@"text",@"@16@0:8",UIView.class,&repostText);if(s!=ARES_READY)return s;
        s=AresOwnMethod(Label,@"expandFadeGradientLayer",@"@16@0:8",UIView.class,&fade);if(s!=ARES_READY)return s;
    }
    IMP original=method_getImplementation(m);SEL selector=method_getName(m);
    if(!original)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(UIView *view){
        ((void(*)(id,SEL))original)(view,selector);
        if(article){if(Exact(view,Article))Attach(view,YES);}else ScanRepost(view);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,hook)){imp_removeBlock(hook);return ARES_QUARANTINED;}
    hooks[k]=hook;return ARES_READY;
}
void AresSetFeedContextActions(BOOL on){
    if(!NSThread.isMainThread)return;
    if(!on){enabled=NO;for(UIView *v in bound.allObjects)Remove(v);return;}
    if(!AresVerifiedHost() || !AresHostExtrasEnabled(@"FeedCopy"))return;
    if(!bound)bound=[NSHashTable weakObjectsHashTable];
    AresStatus r=Install(NO),a=Install(YES);
    enabled=r==ARES_READY || a==ARES_READY;
}
