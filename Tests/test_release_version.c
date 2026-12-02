#include "AresReleaseVersion.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
static int Compare(const char *a,const char *b){return AresCompareStableVersions(a,strlen(a),b,strlen(b));}
int main(void){
    assert(Compare("v0.4.0",ARES_RELEASE_VERSION)==0);
    assert(Compare("0.10.0","0.9.9")==1);
    assert(Compare("0.4.9","0.5.0")==-1);
    assert(Compare("1.0.0","0.999999999.999999999")==1);
    const char *invalid[]={"","v","0.4","v0.4.0-beta","0.4.0+build","00.4.0","0.04.0","0.4.00","-1.0.0","0.4.0 "," 0.4.0","V0.4.0","1.0.0.0","0.4.1000000000","0..0","0.4./","0.4.0/../","0.4.0\n"};
    for(size_t i=0;i<sizeof(invalid)/sizeof(*invalid);i++)assert(Compare(invalid[i],ARES_RELEASE_VERSION)==-2);
    const char embedded[]={'0','.','4','.','0',0,'x'};
    assert(AresCompareStableVersions(embedded,sizeof(embedded),"0.4.0",5)==-2);
    uint32_t out[3]={8,9,10};assert(!AresParseStableVersion("1.2.x",5,out));assert(out[0]==8 && out[1]==9 && out[2]==10);
    unsigned cases=0;
    for(unsigned x=0;x<16;x++)for(unsigned y=0;y<16;y++)for(unsigned z=0;z<16;z++)for(unsigned p=0;p<16;p++){
        char a[40],b[40];snprintf(a,sizeof(a),"v%u.%u.%u",x,y,z);snprintf(b,sizeof(b),"%u.%u.%u",y,x,p);
        unsigned aa=x*256+y*16+z,bb=y*256+x*16+p;
        assert(Compare(a,b)==((aa>bb)-(aa<bb)));cases++;
    }
    printf("PASS: stable version comparison, invalid tags and %u numeric cases\n",cases);
    return 0;
}
