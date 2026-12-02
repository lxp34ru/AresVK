#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Main-thread identity lease for one originally visible view. The owner is
// weak and can hold multiple leases. No private class or global setter hooks.
@interface AresHiddenViewLease:NSObject
@property(nonatomic,weak,readonly,nullable) UIView *owner;
@property(nonatomic,weak,readonly,nullable) UIView *view;
+ (nullable instancetype)leaseForView:(nullable UIView *)view;
+ (nullable instancetype)acquireForOwner:(UIView *)owner view:(UIView *)view;
- (void)restore;
@end
NS_ASSUME_NONNULL_END
