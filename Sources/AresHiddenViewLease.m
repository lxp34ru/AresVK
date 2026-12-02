#import "AresHiddenViewLease.h"
#import <objc/runtime.h>
static char HiddenLeaseKey;
@interface AresHiddenViewLease()
@property(nonatomic,weak,readwrite) UIView *owner,*view;
@property(nonatomic) BOOL accessibilityWasHidden;
@end
@implementation AresHiddenViewLease
+ (instancetype)leaseForView:(UIView *)view{
    if(!NSThread.isMainThread || !view)return nil;
    return objc_getAssociatedObject(view,&HiddenLeaseKey);
}
+ (instancetype)acquireForOwner:(UIView *)owner view:(UIView *)view{
    if(!NSThread.isMainThread || !owner || !view || owner==view ||
       view.hidden || ![view isDescendantOfView:owner] || [self leaseForView:view])return nil;
    AresHiddenViewLease *lease=[self new];lease.owner=owner;lease.view=view;
    lease.accessibilityWasHidden=view.accessibilityElementsHidden;
    objc_setAssociatedObject(view,&HiddenLeaseKey,lease,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    view.accessibilityElementsHidden=YES;view.hidden=YES;
    return lease;
}
- (void)restore{
    if(!NSThread.isMainThread)return;
    UIView *view=self.view;
    BOOL accessibility=self.accessibilityWasHidden;
    self.owner=nil;self.view=nil;
    __attribute__((objc_precise_lifetime)) AresHiddenViewLease *lease=self;
    if(!view || objc_getAssociatedObject(view,&HiddenLeaseKey)!=lease)return;
    objc_setAssociatedObject(view,&HiddenLeaseKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if(view.hidden)view.hidden=NO;
    if(view.accessibilityElementsHidden && !accessibility)view.accessibilityElementsHidden=NO;
}
@end
