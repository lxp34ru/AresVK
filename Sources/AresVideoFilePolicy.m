#import "AresVideoFilePolicy.h"
#import "AresProfilePolicy.h"
#import "AresMediaHTTPPolicy.h"
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#include "AresVideoBoxPolicy.h"
#include "AresBoundedCopyCore.h"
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
NSURL *AresDirectVideoSourceFromFiles(id files){
    if(![files isKindOfClass:NSDictionary.class] || ![files count] || [files count]>32)return nil;
    NSDictionary *sources=files;
    for(NSString *key in @[@"mp4_1080",@"mp4_720",@"mp4_480",@"mp4_360",@"mp4_240",@"mp4_144"]){
        NSURL *url=AresDirectVideoURL(sources[key]);
        if([url.pathExtension.lowercaseString isEqualToString:@"mp4"])return url;
    }
    return nil;
}
BOOL AresVideoResponseAllowed(NSHTTPURLResponse *response,NSURL *source){
    if(![response isKindOfClass:NSHTTPURLResponse.class] || response.statusCode!=200 ||
       !AresDirectVideoURL(source) || ![response.URL isEqual:source])return NO;
    if(!AresMediaIdentityResponse(response))return NO;
    long long length=response.expectedContentLength;
    if(length!=-1 && (length<=0 || (unsigned long long)length>AresVideoFileLimit()))return NO;
    NSString *mime=response.MIMEType.lowercaseString,*ext=source.pathExtension.lowercaseString;
    return ([ext isEqualToString:@"mp4"] && [mime isEqualToString:@"video/mp4"]) ||
           ([ext isEqualToString:@"mov"] && [mime isEqualToString:@"video/quicktime"]);
}
BOOL AresVideoReceivedLengthAllowed(int64_t received,int64_t declared){
    return AresMediaLengthAllowed(received,declared,AresVideoFileLimit());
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
    if(valid)valid=fstat(fd,&after)==0 && AresCopySameSource(&before,&after);
    close(fd);return valid;
}

// The deadline queue never calls AVFoundation. A blocked framework call
// cannot hold the completion lock or postpone the timeout callback.
@interface AresVideoProbeDeadline:NSObject
@property(nonatomic) NSTimeInterval expires;
@property(nonatomic,copy) void (^completion)(BOOL);
@property(nonatomic,copy) dispatch_block_t cleanup;
@property(nonatomic) BOOL timedOut;
- (BOOL)pending;
- (void)registerCleanup:(dispatch_block_t)cleanup;
- (void)finish:(BOOL)value timeout:(BOOL)timeout;
@end
@implementation AresVideoProbeDeadline
- (BOOL)pending{
    @synchronized(self){return self.completion!=nil && NSProcessInfo.processInfo.systemUptime<self.expires;}
}
- (void)registerCleanup:(dispatch_block_t)cleanup{
    if(!cleanup)return;
    BOOL run=NO;
    @synchronized(self){
        if(self.completion)self.cleanup=cleanup;
        else run=self.timedOut;
    }
    if(run)dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),cleanup);
}
- (void)finish:(BOOL)value timeout:(BOOL)timeout{
    void (^done)(BOOL)=nil;dispatch_block_t cleanup=nil;
    @synchronized(self){
        if(!self.completion)return;
        self.timedOut=timeout || NSProcessInfo.processInfo.systemUptime>=self.expires;
        done=self.completion;self.completion=nil;
        if(self.timedOut){value=NO;cleanup=self.cleanup;}
        self.cleanup=nil;
    }
    // Deliver exactly once, without waiting for cancelLoading or other
    // potentially blocked framework operations. No lock covers callbacks.
    if(cleanup)dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),cleanup);
    done(value);
}
@end
void AresRunVideoProbeDeadline(NSTimeInterval seconds,AresVideoProbeWork work,void (^completion)(BOOL)){
    if(!completion)return;
    dispatch_queue_t queue=dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0);
    if(!work || !isfinite(seconds) || seconds<=0 || seconds>60){
        dispatch_async(queue,^{completion(NO);});return;
    }
    AresVideoProbeDeadline *gate=[AresVideoProbeDeadline new];gate.completion=completion;
    gate.expires=NSProcessInfo.processInfo.systemUptime+seconds;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(int64_t)(seconds*NSEC_PER_SEC)),queue,^{[gate finish:NO timeout:YES];});
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        if(![gate pending])return;
        work(^BOOL{return [gate pending];},^(BOOL value){[gate finish:value timeout:NO];},
             ^(dispatch_block_t cleanup){[gate registerCleanup:cleanup];});
    });
}
@interface AresVideoProbeObservation:NSObject
@property(nonatomic,copy) NSDictionary<NSString *,id> *values;
- (void)record:(NSDictionary<NSString *,id> *)values;
- (NSDictionary<NSString *,id> *)snapshot:(BOOL)result started:(NSTimeInterval)started;
@end
@implementation AresVideoProbeObservation
- (void)record:(NSDictionary<NSString *,id> *)values{@synchronized(self){self.values=values;}}
- (NSDictionary<NSString *,id> *)snapshot:(BOOL)result started:(NSTimeInterval)started{
    NSMutableDictionary *report;
    @synchronized(self){report=[self.values mutableCopy]?:[NSMutableDictionary dictionaryWithObject:@"deadline" forKey:@"reason"];}
    NSTimeInterval elapsed=NSProcessInfo.processInfo.systemUptime-started;
    report[@"accepted"]=@(result);report[@"elapsed_ms"]=@(elapsed*1000);report[@"deadline_exceeded"]=@(elapsed>=10);
    return [report copy];
}
@end
void AresProbeVideoFileWithDiagnostics(NSURL *url,void (^completion)(BOOL,NSDictionary<NSString *,id> *)){
    if(!completion)return;
    AresVideoProbeObservation *observation=[AresVideoProbeObservation new];
    NSTimeInterval started=NSProcessInfo.processInfo.systemUptime;
    AresRunVideoProbeDeadline(10,^(BOOL (^pending)(void),void (^deliver)(BOOL),void (^registerCleanup)(dispatch_block_t)){
        if(!AresVideoFileStructureAllowed(url)){
            [observation record:@{@"reason":@"file_structure"}];deliver(NO);return;
        }
        if(!pending()){deliver(NO);return;}
        AVURLAsset *asset=[AVURLAsset URLAssetWithURL:url options:@{
            AVURLAssetPreferPreciseDurationAndTimingKey:@NO
        }];
        registerCleanup(^{[asset cancelLoading];});
        if(!pending()){deliver(NO);return;}
        NSArray<NSString *> *keys=@[@"playable",@"hasProtectedContent",@"duration",@"tracks"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        [asset loadValuesAsynchronouslyForKeys:keys completionHandler:^{
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
                if(!pending())return;
                for(NSString *key in keys){
                    NSError *error=nil;AVKeyValueStatus status=[asset statusOfValueForKey:key error:&error];
                    if(status!=AVKeyValueStatusLoaded){
                        NSString *domain=error.domain?:@"";
                        if(![@[@"",@"AVFoundationErrorDomain",@"NSOSStatusErrorDomain",@"NSCocoaErrorDomain",@"NSURLErrorDomain"] containsObject:domain])domain=@"other";
                        [observation record:@{@"reason":@"key_status",@"key":key,@"status":@(status),@"error_domain":domain,@"error_code":@(error.code)}];
                        deliver(NO);return;
                    }
                }
                double duration=CMTimeGetSeconds(asset.duration);
                BOOL playable=asset.playable,protectedContent=asset.hasProtectedContent;
                NSUInteger tracks=[asset tracksWithMediaType:AVMediaTypeVideo].count;
                BOOL structure=AresVideoFileStructureAllowed(url);
                BOOL valid=playable && !protectedContent && isfinite(duration) && duration>0 && tracks>0 && structure;
                [observation record:@{@"reason":@"metadata",@"playable":@(playable),@"protected":@(protectedContent),
                    @"duration_finite":@(isfinite(duration)),@"duration_positive":@(duration>0),@"video_tracks":@(tracks),@"file_structure":@(structure)}];
                deliver(valid);
            });
        }];
#pragma clang diagnostic pop
    },^(BOOL result){completion(result,[observation snapshot:result started:started]);});
}
void AresProbeVideoFile(NSURL *url,void (^completion)(BOOL)){
    if(completion)AresProbeVideoFileWithDiagnostics(url,^(BOOL value,NSDictionary *__unused diagnostics){completion(value);});
}
