#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Main-queue exclusive reservation of the shared direct-media workflow.
// A stale release cannot clear a newer reservation. Callers verify native
// eligibility separately before acquisition.
@interface AresMediaOperationLease:NSObject
+ (nullable instancetype)acquire;
- (void)releaseReservation;
@end
NS_ASSUME_NONNULL_END
