#include "AresTransferBudget.h"
#include <assert.h>
#include <stdio.h>
#include <limits.h>

int main(void){
    const uint64_t MiB=1024u*1024u, limit=512*MiB, reserve=32*MiB;
    // Known length: count only the remaining network bytes and one complete staged copy.
    assert(AresTransferCapacityEnough(reserve+150*MiB,50*MiB,100*MiB,limit,2,reserve));
    assert(!AresTransferCapacityEnough(reserve+150*MiB-1,50*MiB,100*MiB,limit,2,reserve));
    assert(AresTransferCapacityEnough(reserve+100*MiB,100*MiB,100*MiB,limit,2,reserve));
    // Unknown length: reserve room for the staging copy of all bytes seen so far.
    assert(AresTransferCapacityEnough(reserve+50*MiB,50*MiB,-1,limit,2,reserve));
    assert(!AresTransferCapacityEnough(reserve+50*MiB-1,50*MiB,-1,limit,2,reserve));
    assert(AresTransferCapacityEnough(reserve,0,-1,limit,2,reserve));
    // Photo transfers are moved, not copied. Keep a reserve even when length is unknown.
    assert(AresTransferCapacityEnough(reserve+50*MiB,50*MiB,100*MiB,limit,1,reserve));
    assert(!AresTransferCapacityEnough(reserve+50*MiB-1,50*MiB,100*MiB,limit,1,reserve));
    assert(AresTransferCapacityEnough(reserve,50*MiB,-1,limit,1,reserve));
    assert(!AresTransferCapacityEnough(reserve-1,50*MiB,-1,limit,1,reserve));
    // Photos also need a later library copy of earlier staged originals.
    const uint64_t staged=24*MiB, current=8*MiB, finalPhoto=16*MiB;
    const uint64_t photoReserve=reserve+staged;
    assert(AresTransferCapacityEnough(photoReserve+24*MiB,current,finalPhoto,32*MiB,2,photoReserve));
    assert(!AresTransferCapacityEnough(photoReserve+24*MiB-1,current,finalPhoto,32*MiB,2,photoReserve));
    assert(AresTransferCapacityEnough(reserve+staged+finalPhoto,finalPhoto,finalPhoto,32*MiB,2,photoReserve));
    // Invalid lengths and overflow boundaries fail closed.
    assert(!AresTransferCapacityEnough(UINT64_MAX,limit+1,-1,limit,2,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,1,0,limit,1,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,1,-2,limit,1,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,2,1,limit,1,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,0,(int64_t)limit+1,limit,1,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,0,-1,limit,0,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,0,-1,limit,3,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,0,-1,0,1,reserve));
    assert(!AresTransferCapacityEnough(UINT64_MAX,0,INT64_MAX,UINT64_MAX,2,2));
    assert(AresTransferCapacityEnough(UINT64_MAX,UINT64_MAX,-1,UINT64_MAX,2,0));
    assert(!AresTransferCapacityEnough(UINT64_MAX,UINT64_MAX,-1,UINT64_MAX,2,1));
    unsigned cases=0;
    for(uint64_t available=0;available<=64;available++)for(uint64_t received=0;received<=12;received++)
        for(int64_t expected=-2;expected<=14;expected++)for(unsigned copies=0;copies<=3;copies++){
            uint64_t finalSize=expected<0?received:(uint64_t)expected;
            bool valid=expected>=-1 && expected!=0 && received<=12 && finalSize>=received && finalSize<=12 && copies>=1 && copies<=2;
            bool reference=valid && available>=3+finalSize*copies-received;
            assert(AresTransferCapacityEnough(available,received,expected,12,copies,3)==reference);
            cases++;
        }
    printf("PASS: transfer storage budget, known/unknown length, one/two copies, overflow and %u exhaustive small cases\n",cases);
}
