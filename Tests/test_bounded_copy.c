#define _POSIX_C_SOURCE 200809L
#if defined(__APPLE__)
#define _DARWIN_C_SOURCE 1
#endif
#include "AresBoundedCopyCore.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { SIZE=192*1024+17 };
typedef struct{bool cancelled;unsigned calls;uint64_t last;int mutation;int writer;} State;
static bool Cancel(void *context){return ((State *)context)->cancelled;}
static void Progress(void *context,uint64_t copied,uint64_t total){
    State *s=context;assert(total==SIZE && copied>s->last && copied-s->last<=64*1024 && copied<=total);
    s->last=copied;s->calls++;
    if(s->calls==1){
        if(s->mutation==1)s->cancelled=true;
        if(s->mutation==2)assert(ftruncate(s->writer,100)==0);
        if(s->mutation==3){
            assert(pwrite(s->writer,"Z",1,0)==1);
            // Make the timestamp difference deterministic on coarse filesystems.
            struct timespec times[2]={{0,UTIME_OMIT},{123,0}};assert(futimens(s->writer,times)==0);
        }
        if(s->mutation==4)assert(pwrite(s->writer,"Z",1,SIZE)==1);
    }
}
static void FullWrite(int fd,const unsigned char *data,size_t size){
    size_t off=0;
    while(off<size){ssize_t n=write(fd,data+off,size-off);assert(n>0);off+=(size_t)n;}
}
static void ResetSource(int fd,const unsigned char *data){assert(ftruncate(fd,0)==0 && lseek(fd,0,SEEK_SET)==0);FullWrite(fd,data,SIZE);}
static bool Run(const char *src,const char *dst,State *state){
    int in=open(src,O_RDONLY|O_NOFOLLOW|O_NONBLOCK);assert(in>=0);struct stat st;assert(fstat(in,&st)==0);
    bool ok=AresCopyBoundedPath(in,dst,&st,Cancel,state,Progress,state);assert(close(in)==0);return ok;
}
static void Verify(const char *path,const unsigned char *data,size_t size){
    int fd=open(path,O_RDONLY|O_NOFOLLOW);assert(fd>=0);struct stat st;assert(fstat(fd,&st)==0 && (uint64_t)st.st_size==size);
    unsigned char buffer[4096];size_t off=0;
    while(off<size){ssize_t n=read(fd,buffer,sizeof(buffer));assert(n>0 && (size_t)n<=size-off);assert(!memcmp(buffer,data+off,(size_t)n));off+=(size_t)n;}
    assert(read(fd,buffer,1)==0 && close(fd)==0);
}
int main(void){
    char dir[]="/tmp/ares-copy-XXXXXX";assert(mkdtemp(dir));
    char src[256],dst[256];assert(snprintf(src,sizeof(src),"%s/src",dir)>0);assert(snprintf(dst,sizeof(dst),"%s/dst",dir)>0);
    unsigned char *data=malloc(SIZE);assert(data);for(size_t i=0;i<SIZE;i++)data[i]=(unsigned char)(i*31u+7u);
    int writer=open(src,O_RDWR|O_CREAT|O_EXCL|O_NOFOLLOW,0600);assert(writer>=0);ResetSource(writer,data);
    State state={0};assert(Run(src,dst,&state));assert(state.calls==4 && state.last==SIZE);Verify(src,data,SIZE);Verify(dst,data,SIZE);
    struct stat st;assert(stat(dst,&st)==0 && (st.st_mode&0777)==0600);
    state=(State){0};assert(!Run(src,dst,&state) && !state.calls);Verify(dst,data,SIZE);assert(unlink(dst)==0);
    assert(symlink(src,dst)==0);state=(State){0};assert(!Run(src,dst,&state) && !state.calls);assert(lstat(dst,&st)==0 && S_ISLNK(st.st_mode));Verify(src,data,SIZE);assert(unlink(dst)==0);
    state=(State){.cancelled=true};assert(!Run(src,dst,&state) && !state.calls && access(dst,F_OK)!=0);
    for(int mutation=1;mutation<=4;mutation++){
        ResetSource(writer,data);state=(State){.mutation=mutation,.writer=writer};
        assert(!Run(src,dst,&state) && state.calls>0 && access(dst,F_OK)!=0);
        if(mutation==1){assert(state.calls==1 && state.last==64*1024);Verify(src,data,SIZE);}
    }
    ResetSource(writer,data);
    int in=open(src,O_RDONLY);assert(in>=0 && fstat(in,&st)==0);
    struct stat wrong=st;wrong.st_ino++;assert(!AresCopyBoundedPath(in,dst,&wrong,NULL,NULL,NULL,NULL));
    assert(lseek(in,1,SEEK_SET)==1 && !AresCopyBoundedPath(in,dst,&st,NULL,NULL,NULL,NULL));
    assert(lseek(in,0,SEEK_SET)==0 && ftruncate(writer,SIZE-1)==0 && !AresCopyBoundedPath(in,dst,&st,NULL,NULL,NULL,NULL));
    assert(access(dst,F_OK)!=0 && close(in)==0);
    assert(ftruncate(writer,0)==0 && fstat(writer,&st)==0 && !AresCopyBoundedPath(writer,dst,&st,NULL,NULL,NULL,NULL));
    int directory=open(dir,O_RDONLY);assert(directory>=0 && fstat(directory,&st)==0 && !AresCopyBoundedPath(directory,dst,&st,NULL,NULL,NULL,NULL));assert(close(directory)==0);
    assert(close(writer)==0 && unlink(src)==0 && rmdir(dir)==0);free(data);
    puts("PASS: bounded copy actual files, exact bytes, exclusive output, symlink refusal, cancellation, truncate/modify/grow, stale source and cleanup");
    return 0;
}
