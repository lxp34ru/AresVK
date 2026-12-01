#ifndef ARES_TAB_ORDER_H
#define ARES_TAB_ORDER_H
#include <stddef.h>
#include <stdint.h>

// Input is a complete permutation of native source indices. Only the visible
// projection is emitted. Invalid requests leave the output untouched.
static inline size_t AresProjectTabOrder(unsigned count,const unsigned *order,
    uint32_t hidden,unsigned selected,unsigned *out){
    if(!order || !out || !count || count>12 || selected>=count)return 0;
    uint32_t allowed=(1u<<count)-1u;
    if((hidden&~allowed) || (hidden&(1u<<selected)))return 0;
    unsigned projected[12];size_t length=0;uint32_t seen=0;
    for(unsigned i=0;i<count;i++){
        unsigned index=order[i];if(index>=count)return 0;
        uint32_t bit=1u<<index;if(seen&bit)return 0;seen|=bit;
        if(!(hidden&bit))projected[length++]=index;
    }
    if(!length || length>6 || seen!=allowed)return 0;
    for(size_t i=0;i<length;i++)out[i]=projected[i];
    return length;
}
#endif
