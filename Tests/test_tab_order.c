#include "AresTabOrder.h"
#include <assert.h>
#include <stdio.h>

static unsigned long cases;
static void permutations(unsigned n,unsigned at,unsigned *order,uint32_t used){
    if(at<n){
        for(unsigned i=0;i<n;i++)if(!(used&(1u<<i))){
            order[at]=i;permutations(n,at+1,order,used|(1u<<i));
        }
        return;
    }
    for(uint32_t hidden=0;hidden<(1u<<n);hidden++)for(unsigned selected=0;selected<n;selected++){
        unsigned out[12];for(unsigned i=0;i<12;i++)out[i]=99;
        size_t got=AresProjectTabOrder(n,order,hidden,selected,out);
        if(hidden&(1u<<selected)){
            assert(!got);for(unsigned i=0;i<12;i++)assert(out[i]==99);
        }else{
            size_t k=0;
            for(unsigned i=0;i<n;i++)if(!(hidden&(1u<<order[i])))assert(out[k++]==order[i]);
            assert(got==k && got>0 && got<=6);
            for(size_t i=k;i<12;i++)assert(out[i]==99);
        }
        cases++;
    }
}
int main(void){
    unsigned order[12]={0},out[12]={99};
    for(unsigned n=1;n<=6;n++)permutations(n,0,order,0);
    for(unsigned i=0;i<12;i++)order[i]=i;
    assert(AresProjectTabOrder(12,order,0xfc0,0,out)==6);
    assert(!AresProjectTabOrder(12,order,0,0,out));
    assert(!AresProjectTabOrder(0,order,0,0,out));
    assert(!AresProjectTabOrder(13,order,0,0,out));
    assert(!AresProjectTabOrder(2,order,4,0,out));
    assert(!AresProjectTabOrder(2,order,0,2,out));
    assert(!AresProjectTabOrder(2,NULL,0,0,out));
    assert(!AresProjectTabOrder(2,order,0,0,NULL));
    order[1]=0;assert(!AresProjectTabOrder(2,order,0,0,out));
    order[1]=99;assert(!AresProjectTabOrder(2,order,0,0,out));
    printf("PASS: %lu exhaustive tab order/visibility/selection combinations and invalid input boundaries\n",cases);
}
