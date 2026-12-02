#import "AresMediaOperationLease.h"
static __weak AresMediaOperationLease *current;
@implementation AresMediaOperationLease
+ (instancetype)acquire{
    if(!NSThread.isMainThread || current)return nil;
    AresMediaOperationLease *lease=[self new];current=lease;return lease;
}
- (void)releaseReservation{
    if(NSThread.isMainThread && current==self)current=nil;
}
@end
