#include "AresFeedMarkerPolicy.h"
#include <assert.h>
#include <stdio.h>
int main(void){
    unsigned cases=0;
    for(uint32_t previous=0;previous<64;previous++)for(uint32_t observed=0;observed<64;observed++)for(unsigned same=0;same<2;same++){
        uint32_t expected=(observed==1 || observed==2) && (!same || previous==observed)?observed:0;
        assert(AresFeedMergeParserMask(previous,same,observed)==expected);cases++;
    }
    for(uint32_t marker=0;marker<64;marker++)for(uint64_t a=0;a<16;a++)for(uint64_t b=0;b<16;b++){
        uint32_t expected=(marker==1 || marker==2) && a==b && !(b&1u)?marker:0;
        assert(AresFeedCurrentParserMask(marker,a,b)==expected);cases++;
    }
    assert(AresFeedMergeParserMask(1,true,2)==0);
    assert(AresFeedMergeParserMask(0,true,1)==0);
    assert(AresFeedMergeParserMask(0,false,2)==2);
    assert(!AresFeedCurrentParserMask(2,UINT64_MAX,UINT64_MAX));
    assert(AresFeedCurrentParserMask(2,UINT64_MAX-1,UINT64_MAX-1)==2);
    printf("PASS: %u parser provenance cases, stale/ambiguous observations and epoch boundaries\n",cases);
}
