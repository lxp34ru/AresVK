#include "AresImageGuard.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
static void put32(uint8_t *p,uint32_t v){p[0]=v;p[1]=v>>8;p[2]=v>>16;p[3]=v>>24;}
int main(void){
    uint8_t b[80]={0},out[16],expected[16];for(unsigned i=0;i<16;i++)expected[i]=(uint8_t)(i+17);
    put32(b,0xfeedfacf);put32(b+16,1);put32(b+20,24);put32(b+32,0x1b);put32(b+36,24);memcpy(b+40,expected,16);
    assert(AresReadImageUUID(b,56,out)&&!memcmp(out,expected,16));
    for(size_t n=0;n<56;n++)assert(!AresReadImageUUID(b,n,out));
    put32(b+36,0);assert(!AresReadImageUUID(b,56,out));put32(b+36,24);
    put32(b+20,48);put32(b+16,2);memcpy(b+56,b+32,24);assert(!AresReadImageUUID(b,80,out));
    put32(b+20,24);put32(b+16,1);put32(b+32,0x19);assert(!AresReadImageUUID(b,56,out));
    puts("PASS: Mach-O UUID, truncation, invalid command and duplicate UUID rejection");
    return 0;
}
