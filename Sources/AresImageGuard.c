#include "AresImageGuard.h"
#include <string.h>
static uint32_t read32(const uint8_t *p){return (uint32_t)p[0]|((uint32_t)p[1]<<8)|((uint32_t)p[2]<<16)|((uint32_t)p[3]<<24);}
bool AresReadImageUUID(const uint8_t *b,size_t size,uint8_t out[16]){
    if(!b||!out||size<32||read32(b)!=0xfeedfacf)return false;
    uint32_t n=read32(b+16),commands=read32(b+20);
    if(commands>size-32||commands>1048576||n>commands/8)return false;
    size_t off=32,end=32+(size_t)commands;bool found=false;uint8_t uuid[16];
    for(uint32_t i=0;i<n;i++){
        if(end-off<8)return false;
        uint32_t cmd=read32(b+off),len=read32(b+off+4);
        if(len<8||len%8||len>end-off)return false;
        if(cmd==0x1b){if(found||len!=24)return false;memcpy(uuid,b+off+8,16);found=true;}
        off+=len;
    }
    if(off!=end||!found)return false;
    memcpy(out,uuid,16);return true;
}
