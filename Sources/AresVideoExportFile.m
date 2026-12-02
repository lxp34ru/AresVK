#import "AresVideoExportFile.h"
#import "AresVideoFilePolicy.h"
#include "AresTransferBudget.h"
#import "AresBoundedCopy.h"
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>

@interface AresVideoExportFile()
@property(nonatomic,strong,readwrite) NSURL *fileURL;
@property(nonatomic,strong) NSURL *ownedDirectory;
@end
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
        ok=AresCopyBounded(fd,dest,&st,progress,didCopy);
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
