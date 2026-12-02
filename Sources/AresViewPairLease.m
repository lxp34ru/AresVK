#import "AresViewPairLease.h"
#import <objc/runtime.h>
static char PairKey;
@interface AresViewPairLease()
@property(nonatomic,weak,readwrite) UIView *owner,*first,*second;
@property(nonatomic) BOOL firstInteraction,secondInteraction,firstAccessibility,secondAccessibility;
@end
@implementation AresViewPairLease
+ (instancetype)leaseForObject:(UIView *)object{
    if(!NSThread.isMainThread || !object)return nil;
    return objc_getAssociatedObject(object,&PairKey);
}
+ (instancetype)acquireForOwner:(UIView *)owner first:(UIView *)first second:(UIView *)second{
    if(!NSThread.isMainThread || !owner || !first || !second ||
       owner==first || owner==second || first==second || first.hidden || second.hidden ||
       ![first isDescendantOfView:owner] || ![second isDescendantOfView:owner] ||
       [self leaseForObject:owner] || [self leaseForObject:first] || [self leaseForObject:second])return nil;
    AresViewPairLease *lease=[self new];
    lease.owner=owner;lease.first=first;lease.second=second;
    lease.firstInteraction=first.userInteractionEnabled;lease.secondInteraction=second.userInteractionEnabled;
    lease.firstAccessibility=first.accessibilityElementsHidden;lease.secondAccessibility=second.accessibilityElementsHidden;
    for(UIView *view in @[owner,first,second])objc_setAssociatedObject(view,&PairKey,lease,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    first.accessibilityElementsHidden=YES;second.accessibilityElementsHidden=YES;
    first.userInteractionEnabled=NO;second.userInteractionEnabled=NO;
    first.hidden=YES;second.hidden=YES;
    return lease;
}
static void ReleaseView(UIView *view,AresViewPairLease *lease,BOOL interaction,BOOL accessibility){
    if(!view || objc_getAssociatedObject(view,&PairKey)!=lease)return;
    objc_setAssociatedObject(view,&PairKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // Preserve a distinguishable native change. Identical writes to the
    // leased values cannot be detected without intercepting native setters.
    if(view.hidden)view.hidden=NO;
    if(!view.userInteractionEnabled && interaction)view.userInteractionEnabled=YES;
    if(view.accessibilityElementsHidden && !accessibility)view.accessibilityElementsHidden=NO;
}
- (void)restore{
    if(!NSThread.isMainThread)return;
    UIView *owner=self.owner,*first=self.first,*second=self.second;
    BOOL fi=self.firstInteraction,si=self.secondInteraction,fa=self.firstAccessibility,sa=self.secondAccessibility;
    self.owner=nil;self.first=nil;self.second=nil;
    // The local strong reference keeps the lease alive after removing markers.
    __attribute__((objc_precise_lifetime)) AresViewPairLease *lease=self;
    if(owner && objc_getAssociatedObject(owner,&PairKey)==lease)
        objc_setAssociatedObject(owner,&PairKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    ReleaseView(first,lease,fi,fa);ReleaseView(second,lease,si,sa);
}
@end
