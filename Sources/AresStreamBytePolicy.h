#ifndef ARES_STREAM_BYTE_POLICY_H
#define ARES_STREAM_BYTE_POLICY_H
#include <stdbool.h>
#include <stdint.h>
// Unknown declared length is exactly -1. Check subtraction operands
// before subtracting; never compute an overflowing received + incoming.
static inline bool AresStreamCanAppend(uint64_t received,uint64_t incoming,int64_t declared,uint64_t limit){
    if(!limit || limit>INT64_MAX || received>limit || incoming>limit-received)return false;
    if(declared==-1)return true;
    if(declared<=0 || (uint64_t)declared>limit || received>(uint64_t)declared)return false;
    return incoming<=(uint64_t)declared-received;
}
#endif
