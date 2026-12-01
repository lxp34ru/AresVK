#ifndef ARES_TRANSFER_BUDGET_H
#define ARES_TRANSFER_BUDGET_H
#include <stdbool.h>
#include <stdint.h>

// Free capacity is sampled after received bytes have already been written.
// A second copy (Files staging) needs the entire final size, not just the tail.
// An unknown length (-1) budgets at least the bytes observed so far.
static inline bool AresTransferCapacityEnough(uint64_t available,uint64_t received,
    int64_t expected,uint64_t limit,unsigned copies,uint64_t reserve){
    if(!limit || copies<1 || copies>2 || received>limit || expected<-1 || expected==0)return false;
    uint64_t finalSize=expected<0?received:(uint64_t)expected;
    if(finalSize<received || finalSize>limit || available<reserve)return false;
    uint64_t remaining=finalSize-received;
    available-=reserve;
    if(available<remaining)return false;
    available-=remaining;
    return copies==1 || available>=finalSize;
}
#endif
