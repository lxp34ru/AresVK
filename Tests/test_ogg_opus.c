#include "AresOggOpus.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static void Put32(unsigned char *p,uint32_t v){for(unsigned i=0;i<4;i++)p[i]=(unsigned char)(v>>(i*8));}
static void CRC(unsigned char *p,size_t n){
    memset(p+22,0,4);uint32_t c=0;
    for(size_t i=0;i<n;i++){c^=(uint32_t)p[i]<<24;for(unsigned b=0;b<8;b++)c=c&0x80000000u?(c<<1)^0x04c11db7u:c<<1;}
    Put32(p+22,c);
}
static size_t Page(unsigned char *p,unsigned flags,uint32_t granule,unsigned seq,const unsigned char *packet,size_t n){
    assert(n<255);memset(p,0,28);memcpy(p,"OggS",4);p[5]=flags;Put32(p+6,granule);Put32(p+14,42);Put32(p+18,seq);p[26]=1;p[27]=(unsigned char)n;
    memcpy(p+28,packet,n);CRC(p,28+n);return 28+n;
}
typedef struct{const unsigned char *p;size_t n;} Bytes;
static bool Read(void *ctx,uint64_t at,unsigned char *dst,size_t n){Bytes *b=ctx;if(at>b->n || n>b->n-at)return false;memcpy(dst,b->p+at,n);return true;}
static bool Check(const unsigned char *p,size_t n){Bytes b={p,n};return AresOggOpusAllowed(n,Read,&b);}
int main(int argc,char **argv){
    unsigned char data[256],copy[256];
    const unsigned char head[19]={'O','p','u','s','H','e','a','d',1,1};
    const unsigned char tags[16]={'O','p','u','s','T','a','g','s'};
    const unsigned char packet[]={0xf8,0xff,0xfe};
    size_t a=Page(data,2,0,0,head,sizeof(head)),b=Page(data+a,0,0,1,tags,sizeof(tags));
    size_t c=Page(data+a+b,4,960,2,packet,sizeof(packet)),n=a+b+c;
    assert(Check(data,n));
    for(size_t k=0;k<n;k++)assert(!Check(data,k));
    for(size_t k=0;k<n;k++){memcpy(copy,data,n);copy[k]^=1;assert(!Check(copy,n));}
    memcpy(copy,data,n);copy[n]=0;assert(!Check(copy,n+1));
    memcpy(copy,data,n);copy[a+b+5]=0;CRC(copy+a+b,c);assert(!Check(copy,n));
    memcpy(copy,data,n);Put32(copy+a+b+18,7);CRC(copy+a+b,c);assert(!Check(copy,n));
    memcpy(copy,data,n);Put32(copy+a+b+14,43);CRC(copy+a+b,c);assert(!Check(copy,n));
    memcpy(copy,data,n);Put32(copy+a+b+6,961);CRC(copy+a+b,c);assert(!Check(copy,n));
    memcpy(copy,data,n);copy[28+9]=3;CRC(copy,a);assert(!Check(copy,n));
    memcpy(copy,data,n);copy[a+28+8]=255;CRC(copy+a,b);assert(!Check(copy,n));
    memcpy(copy,data,n);copy[a+b+28]=0xfb;copy[a+b+29]=0;CRC(copy+a+b,c);assert(!Check(copy,n));
    for(int i=1;i<argc;i++){
        FILE *f=fopen(argv[i],"rb");assert(f);assert(!fseek(f,0,SEEK_END));long len=ftell(f);assert(len>0 && len<=64*1024*1024);rewind(f);
        unsigned char *p=malloc((size_t)len);assert(p && fread(p,1,(size_t)len,f)==(size_t)len);fclose(f);
        assert(Check(p,(size_t)len));assert(!Check(p,(size_t)len-1));free(p);
    }
    puts("PASS: Ogg Opus framing, CRC, exact stream, truncation, sequence, flags and bounds");
    return 0;
}
