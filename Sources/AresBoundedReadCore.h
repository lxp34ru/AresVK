#ifndef ARES_BOUNDED_READ_CORE_H
#define ARES_BOUNDED_READ_CORE_H
#include "AresBoundedCopyCore.h"
// Read only a regular file, into caller-owned bounded storage. Return zero
// on failure; callers must discard any partial bytes. Never map the file.
static inline size_t AresReadBoundedPath(const char *path,void *buffer,size_t capacity){
    if(!path || !buffer || !capacity)return 0;
    int fd=open(path,O_RDONLY|O_NOFOLLOW|O_NONBLOCK);
    if(fd<0)return 0;
    struct stat start,end;
    size_t offset=0;
    bool ok=fstat(fd,&start)==0 && S_ISREG(start.st_mode) && start.st_size>0 &&
        (uint64_t)start.st_size<=capacity;
    if(ok){
        size_t size=(size_t)start.st_size;
        while(offset<size){
            size_t want=size-offset;
            if(want>16384)want=16384;
            ssize_t n=read(fd,(unsigned char *)buffer+offset,want);
            if(n<0 && errno==EINTR)continue;
            if(n<=0 || (size_t)n>want){ok=false;break;}
            offset+=(size_t)n;
        }
        if(ok)ok=offset==size && fstat(fd,&end)==0 && AresCopySameSource(&start,&end);
    }
    if(close(fd)!=0)ok=false;
    return ok?offset:0;
}
#endif
