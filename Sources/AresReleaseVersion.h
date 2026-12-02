#ifndef ARES_RELEASE_VERSION_H
#define ARES_RELEASE_VERSION_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#define ARES_RELEASE_VERSION "0.4.0"
// Only canonical stable versions, with an optional lowercase v prefix.
static inline bool AresParseStableVersion(const char *text,size_t size,uint32_t out[3]){
    if(!text || !out || size<5 || size>30)return false;
    size_t i=text[0]=='v'?1:0;
    uint32_t values[3]={0};
    for(unsigned part=0;part<3;part++){
        size_t start=i;
        if(i>=size || text[i]<'0' || text[i]>'9')return false;
        if(text[i]=='0' && i+1<size && text[i+1]>='0' && text[i+1]<='9')return false;
        while(i<size && text[i]>='0' && text[i]<='9'){
            if(i-start>=9)return false;
            values[part]=values[part]*10u+(unsigned)(text[i++]-'0');
        }
        if(part<2){if(i>=size || text[i++]!='.')return false;}
    }
    if(i!=size)return false;
    for(unsigned part=0;part<3;part++)out[part]=values[part];
    return true;
}
// -2 means invalid, otherwise the ordinary three-way numeric comparison.
static inline int AresCompareStableVersions(const char *a,size_t an,const char *b,size_t bn){
    uint32_t av[3],bv[3];
    if(!AresParseStableVersion(a,an,av) || !AresParseStableVersion(b,bn,bv))return -2;
    for(unsigned i=0;i<3;i++){if(av[i]<bv[i])return -1;if(av[i]>bv[i])return 1;}
    return 0;
}
#endif
