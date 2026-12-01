#ifndef ARES_VIDEO_BOX_POLICY_H
#define ARES_VIDEO_BOX_POLICY_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#define ARES_VIDEO_MAX_BYTES (1024ULL*1024*1024)
typedef bool (*AresVideoReadAt)(void *context,uint64_t offset,unsigned char *bytes,size_t count);
static inline uint32_t AresVideoBE32(const unsigned char *p){
    return ((uint32_t)p[0]<<24)|((uint32_t)p[1]<<16)|((uint32_t)p[2]<<8)|p[3];
}
#define ARES_BOX(a,b,c,d) (((uint32_t)(a)<<24)|((uint32_t)(b)<<16)|((uint32_t)(c)<<8)|(uint32_t)(d))
// Conservative structural check for a complete, non-fragmented local ISO BMFF
// candidate. Not a codec, track, DRM, permission or decodability check.
static inline bool AresVideoBoxesAllowed(uint64_t size,AresVideoReadAt readAt,void *context){
    if(!readAt || size<40 || size>ARES_VIDEO_MAX_BYTES)return false;
    bool ftyp=false,moov=false,mdat=false;
    uint64_t offset=0;
    unsigned boxes=0;
    while(offset<size){
        unsigned char h[16];
        uint64_t remaining=size-offset;
        if(++boxes>4096 || remaining<8 || !readAt(context,offset,h,8))return false;
        uint64_t length=AresVideoBE32(h);unsigned header=8;
        uint32_t type=AresVideoBE32(h+4);
        if(length==1){
            if(remaining<16 || !readAt(context,offset+8,h+8,8))return false;
            length=((uint64_t)AresVideoBE32(h+8)<<32)|AresVideoBE32(h+12);header=16;
        }
        // Explicit sizes are required even for the final box. Size zero and
        // overflowed/truncated or non-advancing boxes are not accepted.
        if(length<header || length>remaining)return false;
        if(!ftyp && type!=ARES_BOX('f','t','y','p'))return false;
        switch(type){
            case ARES_BOX('f','t','y','p'):
                if(ftyp || length-header<8 || (length-header)%4)return false;
                ftyp=true;break;
            case ARES_BOX('m','o','o','v'):
                if(moov || length-header<8)return false;
                moov=true;break;
            case ARES_BOX('m','d','a','t'):
                if(length>header)mdat=true;
                break;
            case ARES_BOX('m','o','o','f'):
            case ARES_BOX('s','t','y','p'):
            case ARES_BOX('m','f','r','a'):
            case ARES_BOX('p','s','s','h'):
                return false;
            default:break;
        }
        offset+=length;
    }
    return ftyp && moov && mdat;
}
#undef ARES_BOX
#endif
