#include "AresStreamBytePolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    unsigned long count=0;
    for(uint64_t limit=0;limit<=24;limit++)
        for(uint64_t received=0;received<=26;received++)
            for(uint64_t incoming=0;incoming<=26;incoming++)
                for(int64_t declared=-2;declared<=26;declared++){
                    bool expected=limit>0 && received+incoming<=limit &&
                        (declared==-1 || (declared>0 && (uint64_t)declared<=limit && received+incoming<=(uint64_t)declared));
                    assert(AresStreamCanAppend(received,incoming,declared,limit)==expected);
                    count++;
                }
    assert(AresStreamCanAppend(INT64_MAX-1,1,-1,INT64_MAX));
    assert(!AresStreamCanAppend(INT64_MAX-1,2,-1,INT64_MAX));
    assert(!AresStreamCanAppend(UINT64_MAX,1,-1,INT64_MAX));
    assert(!AresStreamCanAppend(1,UINT64_MAX,-1,INT64_MAX));
    assert(!AresStreamCanAppend(0,0,-1,UINT64_MAX));
    assert(!AresStreamCanAppend(0,0,INT64_MIN,1024));
    assert(AresStreamCanAppend(1024,0,1024,1024));
    assert(!AresStreamCanAppend(1024,1,1024,1024));
    printf("PASS: strict streaming byte budget, %lu exhaustive small cases and overflow boundaries\n",count);
}
