#ifndef ARES_BOUNDED_COPY_H
#define ARES_BOUNDED_COPY_H
#import <Foundation/Foundation.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>
// Read from an already-open regular file, never follow a final-component symlink
// and never copy beyond the measured size. Destination is in a new private dir.
static inline BOOL AresCopyBounded(int input,NSURL *destination,const struct stat *initial,NSProgress *progress,void (^didCopy)(uint64_t,uint64_t)){
    if(progress.cancelled)return NO;
    int output=open(destination.fileSystemRepresentation,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0600);
    if(output<0)return NO;
    unsigned char buffer[64*1024];
    uint64_t remaining=(uint64_t)initial->st_size;
    BOOL ok=YES;
    while(remaining && ok && !progress.cancelled){
        size_t want=(size_t)MIN(remaining,sizeof(buffer));
        ssize_t got=read(input,buffer,want);
        if(got<0 && errno==EINTR)continue;
        if(got<=0){ok=NO;break;}
        size_t sent=0;
        while(sent<(size_t)got && !progress.cancelled){
            ssize_t n=write(output,buffer+sent,(size_t)got-sent);
            if(n<0 && errno==EINTR)continue;
            if(n<=0){ok=NO;break;}
            sent+=(size_t)n;
        }
        if(progress.cancelled || sent!=(size_t)got){ok=NO;break;}
        remaining-=(uint64_t)got;
        if(didCopy)didCopy((uint64_t)initial->st_size-remaining,(uint64_t)initial->st_size);
    }
    struct stat end,copy;
    if(ok)ok=!progress.cancelled && !remaining && fstat(input,&end)==0 && fstat(output,&copy)==0 &&
        end.st_size==initial->st_size && copy.st_size==initial->st_size &&
        end.st_mtimespec.tv_sec==initial->st_mtimespec.tv_sec &&
        end.st_mtimespec.tv_nsec==initial->st_mtimespec.tv_nsec &&
        end.st_ctimespec.tv_sec==initial->st_ctimespec.tv_sec &&
        end.st_ctimespec.tv_nsec==initial->st_ctimespec.tv_nsec;
    if(close(output)!=0)ok=NO;
    return ok;
}
#endif
