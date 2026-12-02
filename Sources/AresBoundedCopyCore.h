#ifndef ARES_BOUNDED_COPY_CORE_H
#define ARES_BOUNDED_COPY_CORE_H
#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>

typedef bool (*AresCopyCancel)(void *context);
typedef void (*AresCopyProgress)(void *context,uint64_t copied,uint64_t total);

static inline bool AresCopySameSource(const struct stat *a,const struct stat *b){
    if(!S_ISREG(a->st_mode) || !S_ISREG(b->st_mode) || a->st_dev!=b->st_dev ||
       a->st_ino!=b->st_ino || a->st_size!=b->st_size)return false;
#if defined(__APPLE__)
    return a->st_mtimespec.tv_sec==b->st_mtimespec.tv_sec && a->st_mtimespec.tv_nsec==b->st_mtimespec.tv_nsec &&
           a->st_ctimespec.tv_sec==b->st_ctimespec.tv_sec && a->st_ctimespec.tv_nsec==b->st_ctimespec.tv_nsec;
#else
    return a->st_mtim.tv_sec==b->st_mtim.tv_sec && a->st_mtim.tv_nsec==b->st_mtim.tv_nsec &&
           a->st_ctim.tv_sec==b->st_ctim.tv_sec && a->st_ctim.tv_nsec==b->st_ctim.tv_nsec;
#endif
}
static inline bool AresCopyIsCancelled(AresCopyCancel cancel,void *context){return cancel && cancel(context);}
// Caller owns the already-open source descriptor and private destination directory.
// Output is created exclusively, never follows the final-component symlink,
// never exceeds the initial size, and is removed on failure. No source mutation.
// Callbacks are synchronous; cancellation is cooperative between I/O operations.
static inline bool AresCopyBoundedPath(int input,const char *destination,const struct stat *initial,
    AresCopyCancel cancel,void *cancelContext,AresCopyProgress progress,void *progressContext){
    struct stat start;
    if(input<0 || !destination || !initial || initial->st_size<=0 ||
       AresCopyIsCancelled(cancel,cancelContext) || fstat(input,&start)!=0 ||
       !AresCopySameSource(initial,&start) || lseek(input,0,SEEK_CUR)!=0)return false;
    int output=open(destination,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0600);
    if(output<0)return false;
    unsigned char buffer[64*1024];
    uint64_t remaining=(uint64_t)initial->st_size,total=remaining;
    bool ok=true;
    while(remaining && ok && !AresCopyIsCancelled(cancel,cancelContext)){
        size_t want=remaining<sizeof(buffer)?(size_t)remaining:sizeof(buffer);
        ssize_t got=read(input,buffer,want);
        if(got<0 && errno==EINTR)continue;
        if(got<=0 || (size_t)got>want){ok=false;break;}
        size_t sent=0;
        while(sent<(size_t)got && !AresCopyIsCancelled(cancel,cancelContext)){
            ssize_t n=write(output,buffer+sent,(size_t)got-sent);
            if(n<0 && errno==EINTR)continue;
            if(n<=0 || (size_t)n>(size_t)got-sent){ok=false;break;}
            sent+=(size_t)n;
        }
        if(AresCopyIsCancelled(cancel,cancelContext) || sent!=(size_t)got){ok=false;break;}
        remaining-=(uint64_t)got;
        if(progress)progress(progressContext,total-remaining,total);
    }
    struct stat end,copy;
    if(ok)ok=!AresCopyIsCancelled(cancel,cancelContext) && !remaining &&
        fstat(input,&end)==0 && AresCopySameSource(initial,&end) &&
        fstat(output,&copy)==0 && S_ISREG(copy.st_mode) && copy.st_size==initial->st_size;
    if(close(output)!=0)ok=false;
    if(!ok)unlink(destination); // only our exclusively created file in a private directory
    return ok;
}
#endif
