#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Main-thread, identity-scoped lease. No private class names or host probing.
// Ownership markers belong to the exact views, even if they are reparented.
@interface AresViewPairLease:NSObject
@property(nonatomic,weak,readonly,nullable) UIView *owner;
@property(nonatomic,weak,readonly,nullable) UIView *first;
@property(nonatomic,weak,readonly,nullable) UIView *second;
+ (nullable instancetype)leaseForObject:(nullable UIView *)object;
+ (nullable instancetype)acquireForOwner:(UIView *)owner first:(UIView *)first second:(UIView *)second;
- (void)restore;
@end
NS_ASSUME_NONNULL_END
