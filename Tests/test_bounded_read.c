#define _POSIX_C_SOURCE 200809L
#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1
#endif
#include "AresBoundedReadCore.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(void){
    enum { LIMIT=65536 };
    char dir[]="/tmp/ares-read-XXXXXX";assert(mkdtemp(dir));
    char file[256],link[256],fifo[256],missing[256];
    assert(snprintf(file,sizeof(file),"%s/file",dir)>0);
    assert(snprintf(link,sizeof(link),"%s/link",dir)>0);
    assert(snprintf(fifo,sizeof(fifo),"%s/fifo",dir)>0);
    assert(snprintf(missing,sizeof(missing),"%s/missing",dir)>0);
    unsigned char *source=malloc(LIMIT+1),*dest=malloc(LIMIT+2);assert(source && dest);
    for(size_t i=0;i<LIMIT+1;i++)source[i]=(unsigned char)(i*13u+11u);
    int fd=open(file,O_WRONLY|O_CREAT|O_EXCL,0600);assert(fd>=0);
    size_t sizes[]={1,16384,16385,LIMIT,LIMIT+1,0};
    for(size_t i=0;i<sizeof(sizes)/sizeof(sizes[0]);i++){
        size_t size=sizes[i];assert(ftruncate(fd,0)==0 && lseek(fd,0,SEEK_SET)==0);
        size_t off=0;while(off<size){ssize_t n=write(fd,source+off,size-off);assert(n>0);off+=(size_t)n;}
        memset(dest,0xA5,LIMIT+2);
        size_t n=AresReadBoundedPath(file,dest+1,LIMIT);
        if(size && size<=LIMIT){assert(n==size && !memcmp(dest+1,source,size));}
        else assert(n==0);
        assert(dest[0]==0xA5 && dest[LIMIT+1]==0xA5);
    }
    assert(ftruncate(fd,1)==0 && close(fd)==0);
    assert(symlink(file,link)==0 && mkfifo(fifo,0600)==0);
    assert(!AresReadBoundedPath(link,dest,LIMIT));
    assert(!AresReadBoundedPath(fifo,dest,LIMIT));
    assert(!AresReadBoundedPath(dir,dest,LIMIT));
    assert(!AresReadBoundedPath(missing,dest,LIMIT));
    assert(!AresReadBoundedPath(NULL,dest,LIMIT));
    assert(!AresReadBoundedPath(file,NULL,LIMIT));
    assert(!AresReadBoundedPath(file,dest,0));
    assert(unlink(link)==0 && unlink(fifo)==0 && unlink(file)==0 && rmdir(dir)==0);
    free(source);free(dest);
    puts("PASS: bounded settings file reads, exact bytes, 64 KiB edge, no buffer overrun, symlink/FIFO/directory/missing/empty rejection");
    return 0;
}
