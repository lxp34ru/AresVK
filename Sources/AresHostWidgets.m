#import "AresHost.h"
#import "AresHostProbe.h"
#import <objc/runtime.h>
static NSString *const Cell=@"_TtC17XBNorthReefZephyr20TopContentWidgetCell";
static NSString *const Showcase=@"VKSAShowcaseMenuViewController";
static NSString *const Services=@"SuperappMenuViewController";
static IMP layoutHook,reuseHook;
static BOOL enabled,quarantine;
static NSHashTable<UICollectionViewCell *> *seen;
static char LeaseKey;
@interface AresWidgetLease:NSObject
@property(nonatomic) BOOL accessibilityHidden,interactionEnabled;
@property(nonatomic,weak) UICollectionView *owner;
@end
@implementation AresWidgetLease
@end
static BOOL Exact(id o,NSString *name){return o && object_getClass(o)==objc_lookUpClass(name.UTF8String);}
AresStatus AresWidgetsStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantine)return ARES_QUARANTINED;
    Method layout=NULL,reuse=NULL;
    AresStatus s=AresOwnMethod(Cell,@"layoutSubviews",@"v16@0:8",UICollectionViewCell.class,&layout);
    if(s!=ARES_READY)return s;
    s=AresOwnMethod(Cell,@"prepareForReuse",@"v16@0:8",UICollectionViewCell.class,&reuse);
    if(s!=ARES_READY)return s;
    if((layoutHook && method_getImplementation(layout)!=layoutHook) || (reuseHook && method_getImplementation(reuse)!=reuseHook))return ARES_QUARANTINED;
    s=AresOwnMethod(Showcase,@"menuCollectionView",@"@16@0:8",UIViewController.class,NULL);
    if(s!=ARES_READY)return s;
    return AresOwnMethod(Services,@"menuViewController",@"@16@0:8",UIViewController.class,NULL);
}
BOOL AresWidgetsEnabled(void){return NSThread.isMainThread && enabled && AresWidgetsStatus()==ARES_READY;}
static id Getter(id target,NSString *name,NSString *selector){
    if(!Exact(target,name))return nil;
    Method m=NULL;if(AresOwnMethod(name,selector,@"@16@0:8",UIViewController.class,&m)!=ARES_READY)return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static UICollectionView *Owner(UICollectionViewCell *cell){
    if(!Exact(cell,Cell) || !cell.window)return nil;
    UICollectionView *collection=nil;
    for(UIView *v=cell.superview;v;v=v.superview)if([v isKindOfClass:UICollectionView.class]){collection=(UICollectionView *)v;break;}
    if(!collection)return nil;
    NSIndexPath *index=[collection indexPathForCell:cell];
    if(!index || [collection cellForItemAtIndexPath:index]!=cell)return nil;
    UIViewController *showcase=nil;
    UIResponder *r=collection;
    for(NSUInteger i=0;r && i<64;i++,r=r.nextResponder)if(Exact(r,Showcase)){showcase=(UIViewController *)r;break;}
    if(!showcase || Getter(showcase,Showcase,@"menuCollectionView")!=collection)return nil;
    UIViewController *services=showcase.parentViewController;
    for(NSUInteger i=0;services && i<16 && !Exact(services,Services);i++)services=services.parentViewController;
    if(!Exact(services,Services) || Getter(services,Services,@"menuViewController")!=showcase)return nil;
    return collection;
}
static void Restore(UICollectionViewCell *cell){
    AresWidgetLease *lease=objc_getAssociatedObject(cell,&LeaseKey);if(!lease)return;
    objc_setAssociatedObject(cell,&LeaseKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // Restore only the leased exact cell; native layout/reuse runs afterwards.
    if(cell.hidden)cell.hidden=NO;
    if(!cell.userInteractionEnabled)cell.userInteractionEnabled=lease.interactionEnabled;
    if(cell.accessibilityElementsHidden)cell.accessibilityElementsHidden=lease.accessibilityHidden;
}
static void Apply(UICollectionViewCell *cell){
    if(!NSThread.isMainThread || !Exact(cell,Cell))return;
    [seen addObject:cell];
    UICollectionView *owner=AresWidgetsEnabled()?Owner(cell):nil;
    AresWidgetLease *lease=objc_getAssociatedObject(cell,&LeaseKey);
    if(lease && (!owner || lease.owner!=owner || cell.selected || cell.highlighted)){
        Restore(cell);lease=nil;
    }
    if(!owner || cell.selected || cell.highlighted)return;
    // Native layout may explicitly unhide the cell. Treat that as a new
    // presentation, not as permission to toggle it on every layout pass.
    if(lease && cell.hidden)return;
    if(lease){
        objc_setAssociatedObject(cell,&LeaseKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if(!cell.userInteractionEnabled)cell.userInteractionEnabled=lease.interactionEnabled;
        if(cell.accessibilityElementsHidden)cell.accessibilityElementsHidden=lease.accessibilityHidden;
    }
    if(cell.hidden)return;
    lease=[AresWidgetLease new];lease.owner=owner;lease.interactionEnabled=cell.userInteractionEnabled;lease.accessibilityHidden=cell.accessibilityElementsHidden;
    objc_setAssociatedObject(cell,&LeaseKey,lease,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    cell.accessibilityElementsHidden=YES;cell.userInteractionEnabled=NO;cell.hidden=YES;
}
static AresStatus Install(NSString *selector,IMP *slot,BOOL reuse){
    Method m=NULL;AresStatus s=AresOwnMethod(Cell,selector,@"v16@0:8",UICollectionViewCell.class,&m);
    if(s!=ARES_READY)return s;
    if(*slot)return method_getImplementation(m)==*slot?ARES_READY:ARES_QUARANTINED;
    IMP original=method_getImplementation(m);SEL cmd=method_getName(m);if(!original)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(UICollectionViewCell *cell){
        if(reuse && NSThread.isMainThread && Exact(cell,Cell))Restore(cell);
        ((void(*)(id,SEL))original)(cell,cmd);
        if(!reuse)Apply(cell);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,hook)){imp_removeBlock(hook);return ARES_QUARANTINED;}
    *slot=hook;return ARES_READY;
}
AresState AresRequestWidgets(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){enabled=NO;for(UICollectionViewCell *cell in seen.allObjects)Restore(cell);return AresRequest(AresWidgetsStatus(),false);}
    AresStatus s=AresWidgetsStatus();if(s!=ARES_READY)return AresRequest(s,true);
    if(!seen)seen=[NSHashTable weakObjectsHashTable];
    s=Install(@"prepareForReuse",&reuseHook,YES);
    if(s==ARES_READY)s=Install(@"layoutSubviews",&layoutHook,NO);
    if(s!=ARES_READY){quarantine=YES;enabled=NO;for(UICollectionViewCell *cell in seen.allObjects)Restore(cell);return AresRequest(s,true);}
    enabled=YES;for(UICollectionViewCell *cell in seen.allObjects)Apply(cell);
    return AresRequest(ARES_READY,true);
}
