#include "AresOggOpus.h"
#include <stdlib.h>
#include <string.h>
#define PAGE_MAX (27u+255u+65025u)
#define PACKET_MAX 65536u
#define FILE_MAX (64ULL*1024*1024)
static uint32_t U32(const unsigned char *p){return (uint32_t)p[0]|(uint32_t)p[1]<<8|(uint32_t)p[2]<<16|(uint32_t)p[3]<<24;}
static uint64_t U64(const unsigned char *p){return (uint64_t)U32(p)|(uint64_t)U32(p+4)<<32;}
static bool FrameLength(const unsigned char *p,size_t end,size_t *pos,size_t *len){
    if(*pos>=end)return false;
    unsigned x=p[(*pos)++];
    if(x>=252){if(*pos>=end)return false;x+=4u*p[(*pos)++];}
    *len=x;return true;
}
// RFC 6716 framing only: no entropy decoding or proof of audio content.
static unsigned PacketSamples(const unsigned char *p,size_t n){
    if(!n)return 0;
    unsigned cfg=p[0]>>3,code=p[0]&3u,count=1;
    static const unsigned silk[]={480,960,1920,2880};
    unsigned samples=cfg<12?silk[cfg&3u]:cfg<16?480u<<(cfg&1u):120u<<(cfg&3u);
    size_t pos=1,end=n,len=0,sum=0;
    if(code==0)return n-1<=1275?samples:0;
    if(code==1)return (n-1)%2==0 && (n-1)/2<=1275?2*samples:0;
    if(code==2){
        if(!FrameLength(p,end,&pos,&len) || len>end-pos || end-pos-len>1275)return 0;
        return 2*samples;
    }
    if(n<2)return 0;
    unsigned flags=p[pos++];count=flags&63u;
    if(!count || count>48 || count*samples>5760)return 0;
    if(flags&64u){
        unsigned b;size_t padding=0;
        do{if(pos>=end)return 0;b=p[pos++];size_t add=b==255?254u:b;
            if(add>end-pos || padding>end-pos-add)return 0;
            padding+=add;
        }while(b==255);
        end-=padding;
    }
    if(flags&128u){
        for(unsigned i=1;i<count;i++){
            if(!FrameLength(p,end,&pos,&len) || len>end-pos || sum>end-pos-len)return 0;
            sum+=len;
        }
        if(sum>end-pos || end-pos-sum>1275)return 0;
    }else if((end-pos)%count || (end-pos)/count>1275)return 0;
    return count*samples;
}
static bool Tags(const unsigned char *p,size_t n){
    if(n<16 || memcmp(p,"OpusTags",8))return false;
    size_t pos=12,vendor=U32(p+8);
    if(vendor>n-pos || n-pos-vendor<4)return false;
    pos+=vendor;uint32_t count=U32(p+pos);pos+=4;
    if(count>1024)return false;
    for(uint32_t i=0;i<count;i++){
        if(n-pos<4)return false;
        size_t len=U32(p+pos);pos+=4;
        if(len>n-pos)return false;
        pos+=len;
    }
    // Accept ordinary zero padding; decline unrecognized comment extensions.
    for(;pos<n;pos++)if(p[pos])return false;
    return true;
}
typedef struct{unsigned char page[PAGE_MAX],packet[PACKET_MAX];uint32_t crc[256];} Scratch;
bool AresOggOpusAllowed(uint64_t size,AresOggReadAt readAt,void *context){
    if(!readAt || size<100 || size>FILE_MAX)return false;
    Scratch *s=malloc(sizeof(*s));if(!s)return false;
    for(unsigned i=0;i<256;i++){
        uint32_t c=(uint32_t)i<<24;
        for(unsigned j=0;j<8;j++)c=c&0x80000000u?(c<<1)^0x04c11db7u:c<<1;
        s->crc[i]=c;
    }
    uint64_t offset=0,total=0,previous=0;uint32_t serial=0,seq=0;
    unsigned phase=0,preskip=0;size_t packetLen=0;bool accepted=false;
    while(offset<size && seq<131072u){
        unsigned char *p=s->page;
        if(size-offset<27 || !readAt(context,offset,p,27) || memcmp(p,"OggS",4) || p[4])break;
        unsigned flags=p[5],segments=p[26];uint64_t granule=U64(p+6);
        if((flags&~7u) || !segments || !!(flags&1u)!=!!packetLen || !!(flags&2u)!=!seq || U32(p+18)!=seq)break;
        if(!seq)serial=U32(p+14);else if(U32(p+14)!=serial)break;
        size_t header=27u+segments,body=0;
        if(size-offset<header || !readAt(context,offset+27,p+27,segments))break;
        for(unsigned i=0;i<segments;i++)body+=p[27+i];
        size_t pageSize=header+body;
        if(pageSize>PAGE_MAX || size-offset<pageSize || !readAt(context,offset+header,p+header,body))break;
        uint32_t crc=0;
        for(size_t i=0;i<pageSize;i++)crc=(crc<<8)^s->crc[(crc>>24)^((i>=22 && i<26)?0:p[i])];
        if(crc!=U32(p+22))break;
        unsigned startPhase=phase;uint64_t pageSamples=0;size_t at=header;bool valid=true;
        for(unsigned i=0;i<segments;i++){
            size_t len=p[27+i];
            if(len>PACKET_MAX-packetLen){valid=false;break;}
            memcpy(s->packet+packetLen,p+at,len);packetLen+=len;at+=len;
            if(len==255)continue;
            if(phase==0){
                unsigned char *h=s->packet;
                if(seq || segments!=1 || packetLen!=19 || memcmp(h,"OpusHead",8) || h[8]!=1 || h[9]<1 || h[9]>2 || h[18]){valid=false;break;}
                preskip=(unsigned)h[10]|(unsigned)h[11]<<8;phase=1;
            }else if(phase==1){
                if(!Tags(s->packet,packetLen) || i+1!=segments){valid=false;break;}phase=2;
            }else{
                unsigned samples=PacketSamples(s->packet,packetLen);
                if(!samples){valid=false;break;}pageSamples+=samples;
            }
            packetLen=0;
        }
        if(!valid)break;
        offset+=pageSize;seq++;
        if(startPhase<2){
            if((flags&4u) || granule!=(packetLen?UINT64_MAX:0) || (startPhase==0 && phase!=1))break;
            continue;
        }
        if(!pageSamples){if(granule!=UINT64_MAX || (flags&4u))break;continue;}
        total+=pageSamples;
        if(flags&4u){
            accepted=!packetLen && offset==size && granule>=previous && granule<=total && granule>preskip;
            break;
        }
        if(granule!=total)break;
        previous=granule;
    }
    free(s);return accepted;
}
