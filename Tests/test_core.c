#include "AresCore.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    unsigned n=0;
    for (unsigned bits=0; bits<256; ++bits) {
        AresProbe p={bits&1,bits&2,bits&4,bits&8,bits&16,bits&32,bits&64,bits&128};
        AresStatus s=AresEvaluate(p);
        assert((s==ARES_READY)==(bits==127));
        assert(AresRequest(s,true).enabled==(bits==127));
        assert(!AresRequest(s,false).enabled);
        assert(AresReason(s)!=NULL && AresReason(s)[0]);
        n++;
    }
    AresProbe a={true,true,true,true,true,true,true,false};
    AresProbe b=a; b.abi_matches=false;
    assert(AresRequest(AresEvaluate(a),true).enabled);
    assert(!AresRequest(AresEvaluate(b),true).enabled);
    a.host_verified=false;
    assert(AresEvaluate(a)==ARES_HOST_CHANGED);
    assert(!AresRequest(AresEvaluate(a),true).enabled);
    printf("PASS: %u probe combinations, enable/disable, module independence and update gate\n",n);
}
