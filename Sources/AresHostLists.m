#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresVisibilityPolicy.h"
#import "AresHiddenViewLease.h"
#import <objc/runtime.h>
#include <math.h>

static NSString *const SearchController=@"DiscoverSearchResultsController";
static NSString *const SearchTabs=@"DiscoverSearchLegoTabsView";
// Exact menu controller from the supplied Hvosty 1.0.4 image.
// Its initializer takes menu sections, and it owns its UITableView data source.
static NSString *const MenuController=@"oag5VNIFqXu8OnwwZ8VeSu4bzNH20e2Y";
static NSMutableSet<NSString *> *enabled;
static NSHashTable<UIView *> *searchViews;
static NSHashTable<UIViewController *> *menuControllers;
static NSMapTable<UIViewController *,UITableView *> *menuOwners;
static NSHashTable<UIView *> *ownedSearch,*ownedMenu;
static char OwnedKey;
typedef struct { __unsafe_unretained NSString *cls,*sel,*abi; int route; IMP hook; } Route;
static Route routes[]={
    {@"DiscoverSearchLegoTabsView",@"layoutSubviews",@"v16@0:8",0,NULL},
    {@"oag5VNIFqXu8OnwwZ8VeSu4bzNH20e2Y",@"tableView:cellForRowAtIndexPath:",@"@32@0:8@16@24",1,NULL},
    {@"oag5VNIFqXu8OnwwZ8VeSu4bzNH20e2Y",@"viewDidLayoutSubviews",@"v16@0:8",2,NULL},
    {@"oag5VNIFqXu8OnwwZ8VeSu4bzNH20e2Y",@"tableView:didSelectRowAtIndexPath:",@"v32@0:8@16@24",3,NULL}
};
static const NSUInteger count=sizeof(routes)/sizeof(routes[0]);
static BOOL quarantined[2];
static int Kind(NSString *key){
    if([AresVisibilityKeys(YES) containsObject:key])return 0;
    if([AresVisibilityKeys(NO) containsObject:key])return 1;
    return -1;
}
BOOL AresHostListFeature(NSString *key){return Kind(key)>=0;}
static BOOL Exact(id obj,NSString *name){return obj && [NSStringFromClass(object_getClass(obj)) isEqualToString:name];}
static AresStatus Check(Route *r,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(r->cls,r->sel,r->abi,r->route==0?UIView.class:UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    if(r->hook && method_getImplementation(m)!=r->hook)return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
static AresStatus Status(int k){
    if(k<0)return ARES_UNIMPLEMENTED;
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(quarantined[k])return ARES_QUARANTINED;
    for(NSUInteger i=0;i<count;i++)if((routes[i].route==0)==(k==0)){
        AresStatus s=Check(&routes[i],NULL);if(s!=ARES_READY)return s;
    }
    if(k==0){
        AresStatus s=AresOwnMethod(SearchController,@"tabsControlView",@"@16@0:8",UIViewController.class,NULL);
        if(s!=ARES_READY)return s;
        s=AresOwnMethod(SearchTabs,@"itemsCount",@"q16@0:8",UIView.class,NULL);if(s!=ARES_READY)return s;
        return AresOwnMethod(SearchTabs,@"selectedIndex",@"q16@0:8",UIView.class,NULL);
    }
    return AresOwnMethod(MenuController,@"tableView",@"@16@0:8",UIViewController.class,NULL);
}
AresStatus AresHostListsStatus(NSString *key){return Status(Kind(key));}
BOOL AresHostListsEnabled(NSString *key){return NSThread.isMainThread && [enabled containsObject:key] && Status(Kind(key))==ARES_READY;}
static id Get(id target,NSString *name,NSString *selector,Class base){
    if(!Exact(target,name))return nil;
    Method m=NULL;if(AresOwnMethod(name,selector,@"@16@0:8",base,&m)!=ARES_READY)return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static NSInteger Number(id target,NSString *selector){
    if(!Exact(target,SearchTabs))return -1;
    Method m=NULL;if(AresOwnMethod(SearchTabs,selector,@"q16@0:8",UIView.class,&m)!=ARES_READY)return -1;
    return ((NSInteger(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static BOOL AnyEnabled(int kind){
    for(NSString *key in AresVisibilityKeys(kind==0))if([enabled containsObject:key])return YES;
    return NO;
}
@interface AresHiddenListState:NSObject
@property(nonatomic,copy) NSString *key;
@property(nonatomic,weak) UIView *owner;
@property(nonatomic,strong) AresHiddenViewLease *lease;
@end
@implementation AresHiddenListState
@end
static void Restore(UIView *v,NSHashTable<UIView *> *owned){
    AresHiddenListState *state=objc_getAssociatedObject(v,&OwnedKey);
    if(!state || ![owned containsObject:v])return;
    [owned removeObject:v];objc_setAssociatedObject(v,&OwnedKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [state.lease restore];
}
static void Hide(UIView *v,UIView *owner,NSString *key,NSHashTable<UIView *> *owned){
    if(!v || !owner || !key || objc_getAssociatedObject(v,&OwnedKey) || v.hidden)return;
    AresHiddenViewLease *lease=[AresHiddenViewLease acquireForOwner:owner view:v];
    if(!lease)return;
    AresHiddenListState *state=[AresHiddenListState new];state.key=key;state.owner=owner;state.lease=lease;
    objc_setAssociatedObject(v,&OwnedKey,state,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[owned addObject:v];
}
static void RestoreOwner(UIView *owner,NSHashTable<UIView *> *owned){
    for(UIView *v in owned.allObjects){
        AresHiddenListState *state=objc_getAssociatedObject(v,&OwnedKey);
        if(!state.owner || state.owner==owner || ![v isDescendantOfView:state.owner])Restore(v,owned);
    }
}
// Only examine the label subtree of an already scoped, specific control or menu cell.
static void AddLabel(NSMutableArray<NSString *> *labels,id value){
    if([value isKindOfClass:NSString.class] && [value length] && [value length]<=80)[labels addObject:value];
}
static NSArray<NSString *> *Labels(UIView *root){
    NSMutableArray<NSString *> *out=[NSMutableArray array];
    AddLabel(out,root.accessibilityLabel);
    if([root isKindOfClass:UIButton.class])AddLabel(out,((UIButton *)root).currentTitle);
    if([root isKindOfClass:UITableViewCell.class]){
        UITableViewCell *cell=(UITableViewCell *)root;
        AddLabel(out,cell.textLabel.text);
        if([cell.contentConfiguration isKindOfClass:UIListContentConfiguration.class])
            AddLabel(out,((UIListContentConfiguration *)cell.contentConfiguration).text);
        root=cell.contentView;
    }
    NSMutableArray<UIView *> *q=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<q.count;i++){
        UIView *v=q[i];
        if(v!=root && v.hidden)continue;
        if([v isKindOfClass:UILabel.class])AddLabel(out,((UILabel *)v).text);
        if(q.count+v.subviews.count>64)return @[]; // uncertain hierarchy
        [q addObjectsFromArray:v.subviews];
    }
    return out;
}
static BOOL IsSearchOwner(UIView *view){
    if(!Exact(view,SearchTabs) || !view.window || view.window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       view.effectiveUserInterfaceLayoutDirection!=UIUserInterfaceLayoutDirectionLeftToRight)return NO;
    UIResponder *r=view;
    for(NSUInteger i=0;r && i<64;i++,r=r.nextResponder){
        if(!Exact(r,SearchController))continue;
        id tabs=Get(r,SearchController,@"tabsControlView",UIViewController.class);
        return [tabs isKindOfClass:UIView.class] && (tabs==view || [view isDescendantOfView:tabs]);
    }
    return NO;
}
static void ApplySearch(UIView *view){
    if(!NSThread.isMainThread)return;
    if(!AnyEnabled(0) || Status(0)!=ARES_READY || !IsSearchOwner(view)){RestoreOwner(view,ownedSearch);return;}
    for(UIView *v in ownedSearch.allObjects){
        AresHiddenListState *state=objc_getAssociatedObject(v,&OwnedKey);
        if(!state.owner || ![v isDescendantOfView:state.owner])Restore(v,ownedSearch);
    }
    [searchViews addObject:view];
    NSInteger n=Number(view,@"itemsCount"),selected=Number(view,@"selectedIndex");
    if(n<2 || n>10 || selected<0 || selected>=n){RestoreOwner(view,ownedSearch);return;}
    NSMutableArray<UIControl *> *controls=[NSMutableArray array];
    NSMutableDictionary<NSValue *,NSString *> *keys=[NSMutableDictionary dictionary];
    NSMutableSet *unique=[NSMutableSet set];
    NSMutableArray<UIView *> *q=[NSMutableArray arrayWithArray:view.subviews];
    if(q.count>512){RestoreOwner(view,ownedSearch);return;}
    for(NSUInteger i=0;i<q.count;i++){
        UIView *v=q[i];
        if([v isKindOfClass:UIControl.class]){
            NSString *key=AresVisibilityMatchLabels(Labels(v),YES);
            if(key){
                if([unique containsObject:key]){RestoreOwner(view,ownedSearch);return;}
                [unique addObject:key];[controls addObject:(UIControl *)v];keys[[NSValue valueWithNonretainedObject:v]]=key;
                continue;
            }
        }
        if(q.count+v.subviews.count>512){RestoreOwner(view,ownedSearch);return;}
        [q addObjectsFromArray:v.subviews];
    }
    if(controls.count!=(NSUInteger)n){RestoreOwner(view,ownedSearch);return;}
    // Require one row with a non-overlapping left-to-right ordering before trusting index.
    [controls sortUsingComparator:^NSComparisonResult(UIControl *a,UIControl *b){
        CGFloat x=CGRectGetMinX([a convertRect:a.bounds toView:view]),y=CGRectGetMinX([b convertRect:b.bounds toView:view]);
        return x<y?NSOrderedAscending:x>y?NSOrderedDescending:NSOrderedSame;
    }];
    CGFloat right=-INFINITY,center=0;
    for(NSUInteger i=0;i<controls.count;i++){
        UIControl *c=controls[i];CGRect rect=[c convertRect:c.bounds toView:view];
        CGFloat x=CGRectGetMinX(rect),y=CGRectGetMidY(rect),end=CGRectGetMaxX(rect);
        if(CGRectIsEmpty(rect)|| !isfinite(x)|| !isfinite(y)|| !isfinite(end)|| x<right-1 ||
           (i>0 && fabs(y-center)>8) || (c.selected && i!=(NSUInteger)selected)){
            RestoreOwner(view,ownedSearch);return;
        }
        if(i==0)center=y;right=end;
    }
    NSMutableSet<NSValue *> *keep=[NSMutableSet set];
    for(NSUInteger i=0;i<controls.count;i++){
        UIControl *c=controls[i];NSValue *identity=[NSValue valueWithNonretainedObject:c];NSString *key=keys[identity];
        if(AresMayHideSearchTab((unsigned)n,(unsigned)selected,(unsigned)i,[enabled containsObject:key],c.selected)){
            [keep addObject:identity];
            AresHiddenListState *state=objc_getAssociatedObject(c,&OwnedKey);
            if(state && (state.owner!=view || ![state.key isEqual:key] || !c.hidden))Restore(c,ownedSearch);
            Hide(c,view,key,ownedSearch);
        }else Restore(c,ownedSearch);
    }
    for(UIView *v in ownedSearch.allObjects){
        AresHiddenListState *state=objc_getAssociatedObject(v,&OwnedKey);
        if(!state.owner || (state.owner==view && ![keep containsObject:[NSValue valueWithNonretainedObject:v]]))Restore(v,ownedSearch);
    }
}
static BOOL IsMenuTable(UIViewController *vc,UITableView *table){
    return Exact(vc,MenuController) && [table isKindOfClass:UITableView.class] &&
        Get(vc,MenuController,@"tableView",UIViewController.class)==table && table.dataSource==(id)vc;
}
static void ApplyMenuCell(UIViewController *vc,UITableView *table,UITableViewCell *cell){
    if(!NSThread.isMainThread || ![cell isKindOfClass:UITableViewCell.class])return;
    if(!IsMenuTable(vc,table) || !table.window ||
       table.window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       ![cell isDescendantOfView:table] || ![table indexPathForCell:cell] || cell.selected || cell.highlighted ||
       !AnyEnabled(1) || Status(1)!=ARES_READY){Restore(cell,ownedMenu);return;}
    NSString *key=AresVisibilityMatchLabels(Labels(cell),NO);
    AresHiddenListState *state=objc_getAssociatedObject(cell,&OwnedKey);
    if(state && (state.owner!=table || ![state.key isEqual:key] || ![enabled containsObject:key] || !cell.hidden))Restore(cell,ownedMenu);
    if(key && [enabled containsObject:key])Hide(cell,table,key,ownedMenu);
}
static void ApplyMenu(UIViewController *vc){
    if(!NSThread.isMainThread)return;
    UITableView *previous=[menuOwners objectForKey:vc];
    UITableView *table=Get(vc,MenuController,@"tableView",UIViewController.class);
    if(previous && (previous!=table || !IsMenuTable(vc,table)))RestoreOwner(previous,ownedMenu);
    if(!IsMenuTable(vc,table)){
        [menuOwners removeObjectForKey:vc];[menuControllers removeObject:vc];
        return;
    }
    [menuOwners setObject:table forKey:vc];
    [menuControllers addObject:vc];
    if(Status(1)!=ARES_READY || !AnyEnabled(1) || !table.window ||
       table.window.windowScene.activationState!=UISceneActivationStateForegroundActive){RestoreOwner(table,ownedMenu);return;}
    NSArray *visible=[table visibleCells];
    for(UIView *v in ownedMenu.allObjects){
        AresHiddenListState *state=objc_getAssociatedObject(v,&OwnedKey);
        if(!state.owner || ![v isDescendantOfView:state.owner] ||
           (state.owner==table && [visible indexOfObjectIdenticalTo:v]==NSNotFound))Restore(v,ownedMenu);
    }
    for(UITableViewCell *cell in visible)ApplyMenuCell(vc,table,cell);
}
static AresStatus Install(Route *r){
    Method m=NULL;AresStatus s=Check(r,&m);if(s!=ARES_READY)return s;
    if(r->hook)return ARES_READY;
    IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return ARES_INIT_FAILED;
    IMP replacement=NULL;
    if(r->route==0)replacement=imp_implementationWithBlock(^void(UIView *v){
        if(NSThread.isMainThread && Exact(v,SearchTabs))RestoreOwner(v,ownedSearch);
        ((void(*)(id,SEL))original)(v,selector);ApplySearch(v);
    });
    else if(r->route==1)replacement=imp_implementationWithBlock(^id(UIViewController *vc,UITableView *table,NSIndexPath *index){
        if(NSThread.isMainThread && IsMenuTable(vc,table)){
            UITableViewCell *existing=[table cellForRowAtIndexPath:index];
            if(existing)Restore(existing,ownedMenu);
            for(UIView *v in ownedMenu.allObjects){
                AresHiddenListState *state=objc_getAssociatedObject(v,&OwnedKey);
                if(!state.owner || ![v isDescendantOfView:state.owner])Restore(v,ownedMenu);
            }
        }
        UITableViewCell *cell=((id(*)(id,SEL,id,id))original)(vc,selector,table,index);
        if(NSThread.isMainThread && [cell isKindOfClass:UITableViewCell.class])ApplyMenuCell(vc,table,cell);
        return cell;
    });
    else if(r->route==2)replacement=imp_implementationWithBlock(^void(UIViewController *vc){
        if(NSThread.isMainThread && Exact(vc,MenuController)){
            UITableView *previous=[menuOwners objectForKey:vc];
            if(previous)RestoreOwner(previous,ownedMenu);
            UITableView *table=Get(vc,MenuController,@"tableView",UIViewController.class);
            if(table!=previous && IsMenuTable(vc,table))RestoreOwner(table,ownedMenu);
        }
        ((void(*)(id,SEL))original)(vc,selector);ApplyMenu(vc);
    });
    else replacement=imp_implementationWithBlock(^void(UIViewController *vc,UITableView *table,NSIndexPath *index){
        if(NSThread.isMainThread && IsMenuTable(vc,table)){
            UITableViewCell *cell=[table cellForRowAtIndexPath:index];
            AresHiddenListState *state=cell?objc_getAssociatedObject(cell,&OwnedKey):nil;
            if(state && AresMenuSelectionMatches(state.key,Labels(cell),
               state.owner==table && [cell isDescendantOfView:table] && [[table indexPathForCell:cell] isEqual:index],
               [ownedMenu containsObject:cell] && [AresHiddenViewLease leaseForView:cell]==state.lease,
               Status(1)==ARES_READY && [enabled containsObject:state.key] && table.window.windowScene.activationState==UISceneActivationStateForegroundActive,
               cell.hidden)){
                [table deselectRowAtIndexPath:index animated:NO];return;
            }
            if(state)Restore(cell,ownedMenu);
        }
        ((void(*)(id,SEL,id,id))original)(vc,selector,table,index);
    });
    if(!replacement)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);return ARES_QUARANTINED;}
    r->hook=replacement;return ARES_READY;
}
static void Refresh(int kind){
    NSHashTable<UIView *> *owned=kind==0?ownedSearch:ownedMenu;
    for(UIView *v in owned.allObjects){
        AresHiddenListState *state=objc_getAssociatedObject(v,&OwnedKey);
        if(!state.owner || ![v isDescendantOfView:state.owner] || ![enabled containsObject:state.key] || Status(kind)!=ARES_READY)Restore(v,owned);
    }
    if(kind==0)for(UIView *v in searchViews.allObjects)ApplySearch(v);
    else for(UIViewController *vc in menuControllers.allObjects)ApplyMenu(vc);
}
AresState AresRequestHostLists(NSString *key,BOOL on){
    int k=Kind(key);if(k<0)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){[enabled removeObject:key];Refresh(k);return AresRequest(Status(k),false);}
    AresStatus s=Status(k);if(s!=ARES_READY)return AresRequest(s,true);
    if(!enabled){
        enabled=[NSMutableSet set];searchViews=[NSHashTable weakObjectsHashTable];menuControllers=[NSHashTable weakObjectsHashTable];
        menuOwners=[NSMapTable weakToWeakObjectsMapTable];
        ownedSearch=[NSHashTable weakObjectsHashTable];ownedMenu=[NSHashTable weakObjectsHashTable];
    }
    for(NSUInteger i=0;i<count;i++)if((routes[i].route==0)==(k==0)){
        s=Install(&routes[i]);if(s!=ARES_READY){
            quarantined[k]=YES;[enabled minusSet:[NSSet setWithArray:AresVisibilityKeys(k==0)]];Refresh(k);
            return AresRequest(s,true);
        }
    }
    [enabled addObject:key];Refresh(k);return AresRequest(ARES_READY,true);
}
void AresResetHostLists(void){
    if(!NSThread.isMainThread)return;
    [enabled removeAllObjects];Refresh(0);Refresh(1);
}
