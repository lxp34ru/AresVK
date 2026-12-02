#import <Foundation/Foundation.h>
#import "AresMediaOperationLease.h"
#include <assert.h>
void TestMediaOperationLease(void){
    assert(NSThread.isMainThread);
    AresMediaOperationLease *first=[AresMediaOperationLease acquire];
    assert(first && ![AresMediaOperationLease acquire]);
    [first releaseReservation];
    AresMediaOperationLease *second=[AresMediaOperationLease acquire];
    assert(second && second!=first);
    [first releaseReservation];assert(![AresMediaOperationLease acquire]);
    [second releaseReservation];[second releaseReservation];
    __weak AresMediaOperationLease *weak=nil;
    @autoreleasepool{
        __attribute__((objc_precise_lifetime)) AresMediaOperationLease *temporary=[AresMediaOperationLease acquire];
        assert(temporary);weak=temporary;assert(![AresMediaOperationLease acquire]);
    }
    assert(!weak);
    AresMediaOperationLease *third=[AresMediaOperationLease acquire];assert(third);
    [third releaseReservation];
    __block BOOL rejected=NO;
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        assert(!NSThread.isMainThread);rejected=![AresMediaOperationLease acquire];
        dispatch_semaphore_signal(done);
    });
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);
    assert(rejected);
    puts("PASS: shared media reservation, contention, stale release, lifetime and off-main rejection");
}
