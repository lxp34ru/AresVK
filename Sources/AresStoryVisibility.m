#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresCore.h"
#import <objc/runtime.h>
#include <stdatomic.h>

typedef struct {
    __unsafe_unretained NSString *cls,*sel,*abi;
    int feature,kind;
    IMP replacement;
} Route;
// 0: top-level stories banner. 1: create-story cell only.
// kind 0=controller layout, 1=cell model setter, 2=cell layout, 3=reuse.
static Route routes[]={
    {@"StoryFeedPreviewViewController",@"viewDidLayoutSubviews",@"v16@0:8",0,0,NULL},
    {@"StoryFeedPreviewModuleViewController",@"viewDidLayoutSubviews",@"v16@0:8",0,0,NULL},
    {@"StoryFeedPreviewCell",@"setViewModel:",@"v24@0:8@16",1,1,NULL},
    {@"StoryFeedPreviewCell",@"layoutSubviews",@"v16@0:8",1,2,NULL},
    {@"StoryFeedPreviewCell",@"prepareForReuse",@"v16@0:8",1,3,NULL},
    {@"StoryFeedAvatarPreviewCell",@"layoutSubviews",@"v16@0:8",1,2,NULL},
    {@"StoryFeedAvatarPreviewCell",@"prepareForReuse",@"v16@0:8",1,3,NULL}
};
static const NSUInteger count=sizeof(routes)/sizeof(routes[0]);
static atomic_bool enabled[2],quarantine[2];
static NSHashTable<UIView *> *owned[2];
static int Kind(NSString *key){
    if([key isEqualToString:@"FeedNoStoryBanner"])return 0;
    if([key isEqualToString:@"NoCreateStory"])return 1;
    return -1;
}
static AresStatus Check(Route *r,Method *out){
    Method m=NULL;AresStatus s=AresOwnMethod(r->cls,r->sel,r->abi,r->feature==0?UIViewController.class:UICollectionViewCell.class,&m);
    if(s!=ARES_READY)return s;
    if(r->replacement && method_getImplementation(m)!=r->replacement)return ARES_QUARANTINED;
    if(out)*out=m;return ARES_READY;
}
static AresStatus Status(int f){
    if(f<0)return ARES_UNIMPLEMENTED;
    if(atomic_load(&quarantine[f]))return ARES_QUARANTINED;
    for(NSUInteger i=0;i<count;i++)if(routes[i].feature==f){
        AresStatus s=Check(&routes[i],NULL);if(s!=ARES_READY)return s;
    }
    if(f==0){
        for(NSString *name in @[@"StoryFeedPreviewViewController",@"StoryFeedPreviewModuleViewController"]){
            AresStatus s=AresOwnMethod(name,@"isTopLevelStoriesFeedController",@"B16@0:8",UIViewController.class,NULL);
            if(s!=ARES_READY)return s;
        }
    }else{
        AresStatus s=AresOwnMethod(@"StoryFeedPreviewCell",@"viewModel",@"@16@0:8",UICollectionViewCell.class,NULL);
        if(s!=ARES_READY)return s;
        s=AresOwnMethod(@"StoryFeedCreateStoryItem",@"kind",@"q16@0:8",NSObject.class,NULL);
        if(s!=ARES_READY)return s;
    }
    return ARES_READY;
}
AresStatus AresStoryVisibilityStatus(NSString *key){return Status(Kind(key));}
BOOL AresStoryVisibilityEnabled(NSString *key){
    int f=Kind(key);return f>=0 && atomic_load(&enabled[f]) && Status(f)==ARES_READY;
}
static void Restore(int f,UIView *v){
    if(!NSThread.isMainThread || !v || ![owned[f] containsObject:v])return;
    [owned[f] removeObject:v];if(v.hidden)v.hidden=NO;
}
static void RestoreAll(int f){
    if(!NSThread.isMainThread)return;
    for(UIView *v in owned[f].allObjects)Restore(f,v);
}
static void DisableOnFault(int f){
    if(atomic_exchange(&enabled[f],false)){
        atomic_store(&quarantine[f],true);
        if(NSThread.isMainThread)RestoreAll(f);
        else dispatch_async(dispatch_get_main_queue(),^{RestoreAll(f);});
    }
}
static BOOL MayApply(int f){
    if(!atomic_load(&enabled[f]))return NO;
    if(!NSThread.isMainThread || Status(f)!=ARES_READY){DisableOnFault(f);return NO;}
    return YES;
}
static void Hide(int f,UIView *view){
    if(!view || view.hidden || !view.window)return;
    if(!owned[f])owned[f]=[NSHashTable weakObjectsHashTable];
    [owned[f] addObject:view];view.hidden=YES;
}
static void ApplyController(UIViewController *vc,NSString *name){
    if(!MayApply(0))return;
    // Do not hide a stories screen opened from a different feature.
    if(![NSStringFromClass(object_getClass(vc)) isEqualToString:name])return;
    Method top=NULL;
    if(AresOwnMethod(name,@"isTopLevelStoriesFeedController",@"B16@0:8",UIViewController.class,&top)!=ARES_READY){DisableOnFault(0);return;}
    UIView *banner=vc.viewIfLoaded;
    UIView *window=banner.window;
    UIViewController *parent=vc.parentViewController;
    // The feature means the compact feed banner, never a full-screen stories page.
    if(!parent || !window || !banner.superview ||
       !AresIsCompactBanner(banner.bounds.size.width,banner.bounds.size.height,
                            window.bounds.size.width,window.bounds.size.height))return;
    if(((BOOL(*)(id,SEL))method_getImplementation(top))(vc,method_getName(top)))Hide(0,banner);
}
static void ApplyCell(UICollectionViewCell *cell){
    if(!MayApply(1))return;
    Method model=NULL;
    if(AresOwnMethod(@"StoryFeedPreviewCell",@"viewModel",@"@16@0:8",UICollectionViewCell.class,&model)!=ARES_READY){DisableOnFault(1);return;}
    // Do not guess enum values or remove any data source entries. Only the exact create item.
    SEL selector=method_getName(model);
    Method actual=class_getInstanceMethod(object_getClass(cell),selector);
    if(!actual || method_getImplementation(actual)!=method_getImplementation(model))return;
    id item=((id(*)(id,SEL))method_getImplementation(model))(cell,selector);
    if([NSStringFromClass(object_getClass(item)) isEqualToString:@"StoryFeedCreateStoryItem"])Hide(1,cell);
}
static AresStatus Install(Route *r){
    Method m=NULL;AresStatus s=Check(r,&m);if(s!=ARES_READY)return s;
    if(r->replacement)return ARES_READY;
    IMP original=method_getImplementation(m);SEL selector=method_getName(m);if(!original)return ARES_INIT_FAILED;
    IMP replacement=NULL;
    if(r->kind==0){
        NSString *name=r->cls;
        replacement=imp_implementationWithBlock(^void(UIViewController *vc){
            if(NSThread.isMainThread)Restore(0,vc.viewIfLoaded);
            ((void(*)(id,SEL))original)(vc,selector);ApplyController(vc,name);
        });
    }else if(r->kind==1){
        replacement=imp_implementationWithBlock(^void(UICollectionViewCell *cell,id model){
            Restore(1,cell);((void(*)(id,SEL,id))original)(cell,selector,model);ApplyCell(cell);
        });
    }else if(r->kind==2){
        replacement=imp_implementationWithBlock(^void(UICollectionViewCell *cell){
            Restore(1,cell);((void(*)(id,SEL))original)(cell,selector);ApplyCell(cell);
        });
    }else{
        replacement=imp_implementationWithBlock(^void(UICollectionViewCell *cell){
            Restore(1,cell);((void(*)(id,SEL))original)(cell,selector);Restore(1,cell);
        });
    }
    if(!replacement)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,replacement)){imp_removeBlock(replacement);return ARES_QUARANTINED;}
    r->replacement=replacement;return ARES_READY;
}
AresState AresRequestStoryVisibility(NSString *key,BOOL on){
    int f=Kind(key);if(f<0)return AresRequest(ARES_UNIMPLEMENTED,false);
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){atomic_store(&enabled[f],false);RestoreAll(f);return AresRequest(Status(f),false);}
    AresStatus s=Status(f);if(s!=ARES_READY)return AresRequest(s,true);
    for(NSUInteger i=0;i<count;i++)if(routes[i].feature==f){
        s=Install(&routes[i]);if(s!=ARES_READY){atomic_store(&enabled[f],false);atomic_store(&quarantine[f],true);RestoreAll(f);return AresRequest(s,true);}
    }
    atomic_store(&enabled[f],true);return AresRequest(ARES_READY,true);
}
