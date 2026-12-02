#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresFeedPolicy.h"
#import "AresViewPairLease.h"
#import <objc/runtime.h>

// Visual-only route for a dedicated recommended-author list in the main feed.
// Never change the native array or guess an author-recommendation parser.
static NSString *const Authors=@"_TtC20GZJasperPebbleGarnet20AuthorsBlockListView";
static NSString *const Header=@"_TtC20GZJasperPebbleGarnet24BlockHeaderComponentView";
static NSString *const Cell=@"PostListTableViewCell";
static NSString *const News=@"NewsContainerViewController";
static NSString *const Feed=@"F25AnyFeedController";
static IMP layoutHook,reuseHook;
static BOOL enabled,quarantine;
static NSHashTable<AresViewPairLease *> *leases;

static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static BOOL MainImageClass(NSString *name){
    Class c=objc_lookUpClass(name.UTF8String);
    const char *path=c?class_getImageName(c):NULL;
    NSString *image=path?[NSString stringWithUTF8String:path]:nil;
    return image && [image.stringByResolvingSymlinksInPath isEqualToString:NSBundle.mainBundle.executablePath.stringByResolvingSymlinksInPath];
}
static AresStatus Check(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    if(quarantine)return ARES_QUARANTINED;
    for(NSString *name in @[Authors,Header,Cell,News,Feed])if(!MainImageClass(name))return ARES_HOST_CHANGED;
    Method layout=NULL,reuse=NULL;
    AresStatus s=AresOwnMethod(Authors,@"layoutSubviews",@"v16@0:8",UIView.class,&layout);
    if(s!=ARES_READY)return s;
    s=AresOwnMethod(Cell,@"prepareForReuse",@"v16@0:8",UITableViewCell.class,&reuse);
    if(s!=ARES_READY)return s;
    if((layoutHook && method_getImplementation(layout)!=layoutHook) ||
       (reuseHook && method_getImplementation(reuse)!=reuseHook))return ARES_QUARANTINED;
    s=AresOwnMethod(Cell,@"contentView",@"@16@0:8",UITableViewCell.class,NULL);
    if(s!=ARES_READY)return s;
    return AresOwnMethod(News,@"currentVisibleViewController",@"@16@0:8",UIViewController.class,NULL);
}
AresStatus AresCreatorsStatus(void){return Check();}
BOOL AresCreatorsEnabled(void){return NSThread.isMainThread && enabled && Check()==ARES_READY;}

static UITableViewCell *CurrentFeedCell(UIView *view){
    if(!Exact(view,Authors) || !view.window ||
       view.window.windowScene.activationState!=UISceneActivationStateForegroundActive)return nil;
    UITableViewCell *cell=nil;
    UITableView *table=nil;
    for(UIView *v=view.superview;v;v=v.superview){
        if([v isKindOfClass:UITableViewCell.class]){
            if(cell || !Exact(v,Cell))return nil;
            cell=(UITableViewCell *)v;
        }
        if([v isKindOfClass:UITableView.class]){table=(UITableView *)v;break;}
    }
    NSIndexPath *index=table&&cell?[table indexPathForCell:cell]:nil;
    if(!index || [table cellForRowAtIndexPath:index]!=cell || ![view isDescendantOfView:cell.contentView])return nil;
    UIViewController *news=nil;
    UIResponder *r=table;
    for(NSUInteger i=0;r && i<64;i++,r=r.nextResponder)if(Exact(r,News)){news=(UIViewController *)r;break;}
    if(!news)return nil;
    Method m=NULL;
    if(AresOwnMethod(News,@"currentVisibleViewController",@"@16@0:8",UIViewController.class,&m)!=ARES_READY)return nil;
    id current=((id(*)(id,SEL))method_getImplementation(m))(news,method_getName(m));
    Class feed=objc_lookUpClass(Feed.UTF8String);
    if(!feed || ![current isKindOfClass:feed] || ![current isKindOfClass:UIViewController.class] ||
       ![cell isDescendantOfView:((UIViewController *)current).viewIfLoaded])return nil;
    return cell;
}
static BOOL HeaderMatches(UIView *header){
    if(!Exact(header,Header))return NO;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:header];
    NSUInteger matches=0;
    for(NSUInteger i=0;i<queue.count;i++){
        UIView *v=queue[i];
        if(v!=header && (v.hidden || v.alpha<0.01))continue;
        if([v isKindOfClass:UILabel.class]){
            NSString *text=((UILabel *)v).text;
            if(AresCreatorHeaderMatches(text.UTF8String))matches++;
            continue;
        }
        if(queue.count+v.subviews.count>64)return NO;
        [queue addObjectsFromArray:v.subviews];
    }
    return matches==1;
}
static UIView *MatchingSiblingHeader(UIView *list,UITableViewCell *cell){
    // Restrict the header to the same immediate parent. A title in a different
    // post or a larger unrelated section is not proof of this list's identity.
    UIView *parent=list.superview;
    if(!parent || ![parent isDescendantOfView:cell.contentView] || parent.subviews.count>32)return nil;
    UIView *header=nil;NSUInteger lists=0;
    for(UIView *sibling in parent.subviews){
        if(Exact(sibling,Authors))lists++;
        if(Exact(sibling,Header)){
            if(header || !HeaderMatches(sibling))return nil;
            header=sibling;
        }
    }
    return lists==1?header:nil;
}
static void RestoreLease(AresViewPairLease *lease){
    if(!lease)return;
    [leases removeObject:lease];[lease restore];
}
static void Restore(UITableViewCell *cell){
    RestoreLease([AresViewPairLease leaseForObject:cell]);
}
static void RestoreAll(void){
    for(AresViewPairLease *lease in leases.allObjects)RestoreLease(lease);
}
static void Apply(UIView *list){
    if(!NSThread.isMainThread || !Exact(list,Authors))return;
    AresViewPairLease *previous=[AresViewPairLease leaseForObject:list];
    UITableViewCell *cell=CurrentFeedCell(list);
    // A view may move to another cell or leave the active feed. Its lease
    // follows the exact identity, even when the previous cell disappeared.
    if(previous && (previous.owner!=cell || !cell))RestoreLease(previous);
    if(!cell)return;
    AresViewPairLease *old=[AresViewPairLease leaseForObject:cell];
    UIView *header=AresCreatorsEnabled()?MatchingSiblingHeader(list,cell):nil;
    if(old && (old.first!=list || old.second!=header || !header)){
        RestoreLease(old);old=nil;
    }
    if(!header || cell.selected || cell.highlighted){if(old)RestoreLease(old);return;}
    if(old){
        if(list.hidden && header.hidden && !list.userInteractionEnabled && !header.userInteractionEnabled &&
           list.accessibilityElementsHidden && header.accessibilityElementsHidden)return;
        // A distinguishable native state change invalidates this lease.
        RestoreLease(old);
    }
    if(list.hidden || header.hidden)return;
    AresViewPairLease *lease=[AresViewPairLease acquireForOwner:cell first:list second:header];
    if(lease)[leases addObject:lease];
}
static AresStatus Install(BOOL reuse){
    Method m=NULL;AresStatus s=AresOwnMethod(reuse?Cell:Authors,reuse?@"prepareForReuse":@"layoutSubviews",
        @"v16@0:8",reuse?UITableViewCell.class:UIView.class,&m);
    if(s!=ARES_READY)return s;
    IMP *slot=reuse?&reuseHook:&layoutHook;
    if(*slot)return method_getImplementation(m)==*slot?ARES_READY:ARES_QUARANTINED;
    IMP original=method_getImplementation(m);SEL selector=method_getName(m);
    if(!original)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(UIView *view){
        if(reuse && NSThread.isMainThread && Exact(view,Cell))Restore((UITableViewCell *)view);
        ((void(*)(id,SEL))original)(view,selector);
        if(!reuse)Apply(view);
    });
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,hook)){imp_removeBlock(hook);return ARES_QUARANTINED;}
    *slot=hook;return ARES_READY;
}
AresState AresRequestCreators(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){enabled=NO;RestoreAll();return AresRequest(Check(),false);}
    AresStatus s=Check();if(s!=ARES_READY)return AresRequest(s,true);
    if(!leases)leases=[NSHashTable weakObjectsHashTable];
    s=Install(YES);if(s==ARES_READY)s=Install(NO);
    if(s!=ARES_READY){enabled=NO;quarantine=YES;RestoreAll();return AresRequest(s,true);}
    enabled=YES;return AresRequest(ARES_READY,true);
}
