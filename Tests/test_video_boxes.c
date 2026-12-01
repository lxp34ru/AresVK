#include "AresVideoBoxPolicy.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>

typedef struct {const unsigned char *p;size_t n;size_t reads;} Memory;
static bool readMemory(void *context,uint64_t off,unsigned char *out,size_t count){
    Memory *m=context;m->reads++;
    if(off>m->n || count>m->n-off)return false;
    memcpy(out,m->p+(size_t)off,count);return true;
}
static bool check(const unsigned char *p,size_t n){Memory m={p,n,0};return AresVideoBoxesAllowed(n,readMemory,&m);}
static void be32(unsigned char *p,uint32_t v){p[0]=v>>24;p[1]=v>>16;p[2]=v>>8;p[3]=v;}
static size_t box(unsigned char *p,const char *type,size_t n){be32(p,(uint32_t)n);memcpy(p+4,type,4);if(n>8)memset(p+8,0,n-8);return n;}
static bool readFile(void *context,uint64_t off,unsigned char *out,size_t count){
    FILE *f=context;return !fseek(f,(long)off,SEEK_SET)&&fread(out,1,count,f)==count;
}
int main(int argc,char **argv){
    unsigned char good[48]={0};size_t n=0;
    n+=box(good+n,"ftyp",16);n+=box(good+n,"moov",16);n+=box(good+n,"mdat",16);
    assert(n==sizeof(good)&&check(good,n));
    for(size_t i=0;i<n;i++)assert(!check(good,i));
    unsigned char data[64];
    for(unsigned index=0;index<3;index++)for(uint32_t length=0;length<65;length++){
        memcpy(data,good,n);be32(data+16*index,length);
        // Only the original box sizes are valid for these exact bytes.
        assert(check(data,n)==(length==16));
    }
    for(const char **type=(const char *[]){"moof","styp","mfra","pssh","moov","ftyp",NULL};*type;type++){
        memcpy(data,good,n);box(data+n,*type,16);assert(!check(data,n+16));
    }
    memcpy(data,good,n);memcpy(data,"\0\0\0\1ftyp",8);memset(data+8,0xff,8);assert(!check(data,n));
    n=box(data,"ftyp",16);be32(data+n,1);memcpy(data+n+4,"moov",4);memset(data+n+8,0,8);data[n+15]=24;memset(data+n+16,0,8);n+=24;n+=box(data+n,"mdat",16);assert(check(data,n));
    assert(!AresVideoBoxesAllowed(ARES_VIDEO_MAX_BYTES+1,readMemory,NULL));
    assert(!AresVideoBoxesAllowed(48,NULL,NULL));
    size_t manySize=48+4096*8;unsigned char *many=malloc(manySize);assert(many);memcpy(many,good,48);
    for(size_t i=48;i<manySize;i+=8)box(many+i,"free",8);
    assert(!check(many,manySize));free(many);
    for(int i=1;i<argc;i++){
        FILE *f=fopen(argv[i],"rb");assert(f);assert(!fseek(f,0,SEEK_END));long end=ftell(f);assert(end>0);
        assert(AresVideoBoxesAllowed((uint64_t)end,readFile,f));
        assert(!AresVideoBoxesAllowed((uint64_t)end-1,readFile,f));fclose(f);
    }
    puts("PASS: video box structure, bounds, extended sizes, forbidden boxes, truncation and actual file samples");
}
