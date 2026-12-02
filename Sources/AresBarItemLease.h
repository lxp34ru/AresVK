#import <UIKit/UIKit.h>
NS_ASSUME_NONNULL_BEGIN
// Main-thread ownership of a visibility change to an originally visible
// standard bar item. This is presentation only, not a call-action classifier.
@interface AresBarItemLease:NSObject
@property(nonatomic,weak,readonly,nullable) UINavigationItem *owner;
@property(nonatomic,weak,readonly,nullable) UIBarButtonItem *item;
@property(nonatomic,readonly) NSUInteger kind;
+ (nullable instancetype)leaseForItem:(nullable UIBarButtonItem *)item;
+ (BOOL)owner:(UINavigationItem *)owner containsItem:(UIBarButtonItem *)item;
+ (nullable instancetype)acquireForOwner:(UINavigationItem *)owner item:(UIBarButtonItem *)item kind:(NSUInteger)kind;
- (void)restore;
@end
NS_ASSUME_NONNULL_END
