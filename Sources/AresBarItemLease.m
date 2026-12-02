#import "AresBarItemLease.h"
#import <objc/runtime.h>
static char BarLeaseKey;
@interface AresBarItemLease()
@property(nonatomic,weak,readwrite) UINavigationItem *owner;
@property(nonatomic,weak,readwrite) UIBarButtonItem *item;
@property(nonatomic,readwrite) NSUInteger kind;
@end
@implementation AresBarItemLease
+ (instancetype)leaseForItem:(UIBarButtonItem *)item{
    if(!NSThread.isMainThread || !item)return nil;
    return objc_getAssociatedObject(item,&BarLeaseKey);
}
+ (BOOL)owner:(UINavigationItem *)owner containsItem:(UIBarButtonItem *)item{
    if(!NSThread.isMainThread || !owner || !item)return NO;
    return (owner.leftBarButtonItems && [owner.leftBarButtonItems indexOfObjectIdenticalTo:item]!=NSNotFound) ||
           (owner.rightBarButtonItems && [owner.rightBarButtonItems indexOfObjectIdenticalTo:item]!=NSNotFound);
}
+ (instancetype)acquireForOwner:(UINavigationItem *)owner item:(UIBarButtonItem *)item kind:(NSUInteger)kind{
    if(!NSThread.isMainThread || kind>1 || ![self owner:owner containsItem:item] ||
       ![item respondsToSelector:@selector(isHidden)] || ![item respondsToSelector:@selector(setHidden:)] ||
       item.hidden || [self leaseForItem:item] || item.customView || item.primaryAction || item.menu ||
       !item.target || !item.action)return nil;
    AresBarItemLease *lease=[self new];lease.owner=owner;lease.item=item;lease.kind=kind;
    objc_setAssociatedObject(item,&BarLeaseKey,lease,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    item.hidden=YES;
    return lease;
}
- (void)restore{
    if(!NSThread.isMainThread)return;
    UIBarButtonItem *item=self.item;self.owner=nil;self.item=nil;
    __attribute__((objc_precise_lifetime)) AresBarItemLease *lease=self;
    if(!item || objc_getAssociatedObject(item,&BarLeaseKey)!=lease)return;
    objc_setAssociatedObject(item,&BarLeaseKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    // Ownership is based on identity, not current target/action or membership.
    // Equal native hidden writes cannot be distinguished without broad hooks.
    if(item.hidden)item.hidden=NO;
}
@end
