#import "AresVideoExportFile.h"
#import "AresVideoFilePolicy.h"
#include "AresTransferBudget.h"
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>

@interface AresVideoExportFile()
@property(nonatomic,strong,readwrite) NSURL *fileURL;
@property(nonatomic,strong) NSURL *ownedDirectory;
@end
// Read from an already-open regular file, never follow a final-component symlink
// and never copy beyond the measured size. Destination is in a new private dir.
static BOOL CopyBounded(int input,NSURL *destination,const struct stat *initial,NSProgress *progress,void (^didCopy)(uint64_t,uint64_t)){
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
@implementation AresVideoExportFile
+ (void)stageVideoAtURL:(NSURL *)source temporaryRoot:(NSURL *)root completion:(void (^)(AresVideoExportFile *))completion{
    NSProgress *progress=[NSProgress progressWithTotalUnitCount:1];
    [self stageVideoAtURL:source temporaryRoot:root progress:progress didCopy:nil completion:completion];
}
+ (void)stageVideoAtURL:(NSURL *)source temporaryRoot:(NSURL *)root progress:(NSProgress *)progress
               didCopy:(void (^)(uint64_t,uint64_t))didCopy completion:(void (^)(AresVideoExportFile *))completion{
    if(!completion)return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        if(!progress || progress.cancelled || ![source isKindOfClass:NSURL.class] || ![root isKindOfClass:NSURL.class] ||
           !source.isFileURL || !root.isFileURL || !AresVideoFileStructureAllowed(source)){
            completion(nil);return;
        }
        NSNumber *directory=nil,*link=nil,*capacity=nil;
        if(![root getResourceValue:&directory forKey:NSURLIsDirectoryKey error:nil] || !directory.boolValue ||
           ![root getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue){
            completion(nil);return;
        }
        const char *path=source.fileSystemRepresentation;
        int fd=path?open(path,O_RDONLY|O_NOFOLLOW|O_NONBLOCK):-1;
        if(fd<0){completion(nil);return;}
        struct stat st;
        BOOL ok=fstat(fd,&st)==0 && S_ISREG(st.st_mode) && st.st_size>0 &&
            (uint64_t)st.st_size<=AresVideoFileLimit();
        if(ok && [root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity)
            ok=AresTransferCapacityEnough(capacity.unsignedLongLongValue,0,st.st_size,AresVideoFileLimit(),1,32ULL*1024*1024);
        if(!ok || progress.cancelled){close(fd);completion(nil);return;}
        NSFileManager *fm=NSFileManager.defaultManager;
        NSURL *dir=[root URLByAppendingPathComponent:[@"AresVK-video-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
        if(![fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){
            close(fd);completion(nil);return;
        }
        NSURL *dest=[dir URLByAppendingPathComponent:[@"video" stringByAppendingPathExtension:source.pathExtension.lowercaseString]];
        ok=CopyBounded(fd,dest,&st,progress,didCopy);
        close(fd);
        if(!ok || progress.cancelled){[fm removeItemAtURL:dir error:nil];completion(nil);return;}
        AresVideoExportFile *result=[self new];result.ownedDirectory=dir;result.fileURL=dest;
        AresProbeVideoFile(dest,^(BOOL playable){
            if(!playable || progress.cancelled){[result discard];completion(nil);return;}
            completion(result);
        });
    });
}
- (void)discard{
    @synchronized(self){
        NSURL *dir=self.ownedDirectory;if(!dir)return;
        self.ownedDirectory=nil;[NSFileManager.defaultManager removeItemAtURL:dir error:nil];
    }
}
- (void)dealloc{[self discard];}
@end
