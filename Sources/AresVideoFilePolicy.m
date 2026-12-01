#import "AresVideoFilePolicy.h"
#import "AresProfilePolicy.h"
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#include "AresVideoBoxPolicy.h"
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>
#include <errno.h>

BOOL AresVideoExportEligible(BOOL verifiedContext,BOOL canDownloadToDevice,BOOL restricted,BOOL protectedContent){
    return verifiedContext && canDownloadToDevice && !restricted && !protectedContent;
}
unsigned long long AresVideoFileLimit(void){return ARES_VIDEO_MAX_BYTES;}
static BOOL VideoExtension(NSString *ext){
    return [ext isEqualToString:@"mp4"] || [ext isEqualToString:@"mov"];
}
NSURL *AresDirectVideoURL(id value){
    NSURL *url=AresProfileImageURL(value);
    return VideoExtension(url.pathExtension.lowercaseString)?url:nil;
}
BOOL AresVideoResponseAllowed(NSHTTPURLResponse *response,NSURL *source){
    if(![response isKindOfClass:NSHTTPURLResponse.class] || response.statusCode!=200 ||
       !AresDirectVideoURL(source) || ![response.URL isEqual:source])return NO;
    NSString *encoding=[response valueForHTTPHeaderField:@"Content-Encoding"];
    if(encoding.length && ![encoding.lowercaseString isEqualToString:@"identity"])return NO;
    if([response valueForHTTPHeaderField:@"Content-Range"].length)return NO;
    long long length=response.expectedContentLength;
    if(length!=-1 && (length<=0 || (unsigned long long)length>AresVideoFileLimit()))return NO;
    NSString *mime=response.MIMEType.lowercaseString,*ext=source.pathExtension.lowercaseString;
    return ([ext isEqualToString:@"mp4"] && [mime isEqualToString:@"video/mp4"]) ||
           ([ext isEqualToString:@"mov"] && [mime isEqualToString:@"video/quicktime"]);
}
BOOL AresVideoReceivedLengthAllowed(int64_t received,int64_t declared){
    return received>0 && (uint64_t)received<=AresVideoFileLimit() &&
        (declared==-1 || declared==received);
}
static bool ReadAt(void *context,uint64_t offset,unsigned char *bytes,size_t count){
    int fd=*(int *)context;
    size_t got=0;
    while(got<count){
        ssize_t n=pread(fd,bytes+got,count-got,(off_t)(offset+got));
        if(n<0 && errno==EINTR)continue;
        if(n<=0)return false;
        got+=(size_t)n;
    }
    return true;
}
BOOL AresVideoFileStructureAllowed(NSURL *url){
    if(![url isKindOfClass:NSURL.class] || !url.isFileURL || !VideoExtension(url.pathExtension.lowercaseString))return NO;
    const char *path=url.fileSystemRepresentation;
    if(!path)return NO;
    // Refuse symlinks and avoid blocking on a FIFO before checking its type.
    int fd=open(path,O_RDONLY|O_NOFOLLOW|O_NONBLOCK);
    if(fd<0)return NO;
    struct stat before,after;
    BOOL valid=fstat(fd,&before)==0 && S_ISREG(before.st_mode) && before.st_size>0 &&
      AresVideoBoxesAllowed((uint64_t)before.st_size,ReadAt,&fd);
    if(valid)valid=fstat(fd,&after)==0 && before.st_size==after.st_size &&
      before.st_mtimespec.tv_sec==after.st_mtimespec.tv_sec && before.st_mtimespec.tv_nsec==after.st_mtimespec.tv_nsec;
    close(fd);return valid;
}

void AresProbeVideoFile(NSURL *url,void (^completion)(BOOL)){
    if(!completion)return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        if(!AresVideoFileStructureAllowed(url)){completion(NO);return;}
        AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:@{
            AVURLAssetPreferPreciseDurationAndTimingKey:@NO
        }];
        NSArray<NSString *> *keys=@[@"playable",@"hasProtectedContent",@"duration",@"tracks"];
        // The asynchronous key-loading interface is supported by the deployment
        // target. No synchronous asset property load is performed on the UI thread.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        // Serialize delivery and timeout; an AVFoundation callback after the
        // deadline cannot report success or invoke completion a second time.
        dispatch_queue_t resultQueue=dispatch_queue_create("org.aresvk.video.probe",DISPATCH_QUEUE_SERIAL);
        __block BOOL delivered=NO;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,10*NSEC_PER_SEC),resultQueue,^{
            if(delivered)return;
            delivered=YES;[asset cancelLoading];completion(NO);
        });
        [asset loadValuesAsynchronouslyForKeys:keys completionHandler:^{
            dispatch_async(resultQueue,^{
                if(delivered)return;
                delivered=YES;
                for(NSString *key in keys)
                    if([asset statusOfValueForKey:key error:nil]!=AVKeyValueStatusLoaded){completion(NO);return;}
                double duration=CMTimeGetSeconds(asset.duration);
                BOOL valid=asset.playable && !asset.hasProtectedContent &&
                    isfinite(duration) && duration>0 && [asset tracksWithMediaType:AVMediaTypeVideo].count>0 &&
                    AresVideoFileStructureAllowed(url);
                completion(valid);
            });
        }];
#pragma clang diagnostic pop
    });
}
