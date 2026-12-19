#import "PhotosFixture.h"
#import <Photos/Photos.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#import "AresPhotoFilePolicy.h"
#import "AresRuntime.h"
#import "AresPhotosCommit.h"
#import "AresVideoExportFile.h"
#import "../GeneratedVideoFixture.h"
#include <assert.h>

void AresExportFixtureVideo(NSProgress *progress,
    void (^didCopy)(uint64_t, uint64_t), void (^willSave)(void),
    void (^completion)(AresFixtureVideoResult)){
    assert(NSThread.isMainThread && !AresVerifiedHost());
    if(progress.cancelled){completion(AresFixtureVideoCancelled);return;}
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(status!=PHAuthorizationStatusAuthorized && status!=PHAuthorizationStatusLimited){
        completion(AresFixtureVideoPermissionDenied);return;
    }

    dispatch_queue_t worker=dispatch_get_global_queue(QOS_CLASS_UTILITY,0);
    dispatch_async(worker,^{
        NSFileManager *fm=NSFileManager.defaultManager;
        NSData *movie=AresGeneratedH264Fixture();
        NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
        NSURL *source=[root URLByAppendingPathComponent:@"fixture.mp4"];
        if(![fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){
            dispatch_async(dispatch_get_main_queue(),^{completion(AresFixtureVideoFailed);});
            return;
        }
        BOOL wrote=!progress.cancelled && [movie writeToURL:source atomically:YES];
        void (^finish)(AresVideoExportFile *, AresFixtureVideoResult)=^(AresVideoExportFile *stage,AresFixtureVideoResult result){
            dispatch_async(worker,^{
                BOOL preserved=(!wrote || [[NSData dataWithContentsOfURL:source] isEqual:movie]) &&
                    (!stage || [[NSData dataWithContentsOfURL:stage.fileURL] isEqual:movie]);
                [stage discard];
                BOOL cleaned=[fm removeItemAtURL:root error:nil];
                dispatch_async(dispatch_get_main_queue(),^{completion(preserved && cleaned?result:AresFixtureVideoFailed);});
            });
        };
        if(progress.cancelled){finish(nil,AresFixtureVideoCancelled);return;}
        if(!wrote){finish(nil,AresFixtureVideoFailed);return;}

        [AresVideoExportFile stageVideoAtURL:source temporaryRoot:root progress:progress
            didCopy:^(uint64_t copied,uint64_t total){
                dispatch_async(dispatch_get_main_queue(),^{if(!progress.cancelled)didCopy(copied,total);});
            } completion:^(AresVideoExportFile *stage){
                dispatch_async(dispatch_get_main_queue(),^{
                    if(progress.cancelled){finish(stage,AresFixtureVideoCancelled);return;}
                    if(!stage){finish(nil,AresFixtureVideoFailed);return;}
                    // This is the last cancellable point. The caller displays
                    // the system save phase without promising a rollback.
                    willSave();
                    BOOL accepted=AresCommitValidatedPhotosFiles(@[stage.fileURL],AresPhotosKindVideo,
                        ^(BOOL ok,NSUInteger count,NSError *error){
                            if(!ok)NSLog(@"Fixture video Photos failed: %@",error);
                            finish(stage,ok && count==1?AresFixtureVideoSaved:AresFixtureVideoFailed);
                        });
                    if(!accepted)finish(stage,AresFixtureVideoFailed);
                });
            }];
    });
}

static NSURL *MakePNG(NSURL *root,NSUInteger index){
    NSURL *file=[root URLByAppendingPathComponent:[NSString stringWithFormat:@"fixture-%lu.png",(unsigned long)index]];
    CGColorSpaceRef color=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(NULL,8,8,8,32,color,kCGImageAlphaPremultipliedLast);CGColorSpaceRelease(color);assert(ctx);
    CGContextSetRGBFillColor(ctx,index?0:1,index?1:0,0,1);CGContextFillRect(ctx,CGRectMake(0,0,8,8));
    CGImageRef image=CGBitmapContextCreateImage(ctx);CGContextRelease(ctx);assert(image);
    CGImageDestinationRef dest=CGImageDestinationCreateWithURL((__bridge CFURLRef)file,CFSTR("public.png"),1,NULL);assert(dest);
    CGImageDestinationAddImage(dest,image,NULL);assert(CGImageDestinationFinalize(dest));CFRelease(dest);CGImageRelease(image);
    assert(AresPhotoFileValid(file,@"image/png"));return file;
}
static NSUInteger Submit(NSArray<NSURL *> *files,AresPhotosKind kind,BOOL expected){
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block BOOL accepted=NO,success=NO;
    __block NSUInteger requested=0;
    __block NSError *failure=nil;
    dispatch_sync(dispatch_get_main_queue(),^{
        accepted=AresCommitValidatedPhotosFiles(files,kind,^(BOOL ok,NSUInteger count,NSError *error){
            assert(NSThread.isMainThread);
            success=ok;requested=count;failure=error;dispatch_semaphore_signal(done);
        });
    });
    assert(accepted==expected);
    if(!expected)return 0;
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC))==0);
    if(!success)NSLog(@"Fixture Photos failed: %@",failure);
    assert(success && requested==files.count);
    return requested;
}
static void VerifyFixtureVideo(AresFixtureVideoResult expected,BOOL cancelWhenCopied){
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    NSProgress *progress=[NSProgress progressWithTotalUnitCount:1];
    uint64_t length=AresGeneratedH264Fixture().length;
    __block uint64_t copied=0;
    __block BOOL submitting=NO;
    dispatch_sync(dispatch_get_main_queue(),^{
        AresExportFixtureVideo(progress,^(uint64_t received,uint64_t total){
            assert(NSThread.isMainThread && !submitting && total==length && received>copied && received<=total);
            copied=received;
            if(cancelWhenCopied)[progress cancel];
        },^{
            assert(NSThread.isMainThread && copied==length && !submitting);
            submitting=YES;
        },^(AresFixtureVideoResult result){
            assert(NSThread.isMainThread && result==expected && submitting==(result==AresFixtureVideoSaved));
            if(cancelWhenCopied)assert(copied>0 && progress.cancelled);
            if(result==AresFixtureVideoPermissionDenied)assert(copied==0);
            dispatch_semaphore_signal(done);
        });
    });
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC))==0);
}
NSDictionary *RunFixturePhotos(BOOL granted){
    assert(!NSThread.isMainThread && !AresVerifiedHost());
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    BOOL allowed=status==PHAuthorizationStatusAuthorized || status==PHAuthorizationStatusLimited;
    assert(allowed==granted);
    if(!granted)assert(status==PHAuthorizationStatusDenied || status==PHAuthorizationStatusRestricted);
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]);
    NSArray<NSURL *> *files=@[MakePNG(root,0),MakePNG(root,1)];
    NSArray<NSData *> *original=@[[NSData dataWithContentsOfURL:files[0]],[NSData dataWithContentsOfURL:files[1]]];
    // Duplicate, missing, wrong-kind and symlink inputs must never submit a
    // transaction, even when add-only permission is granted.
    assert(Submit(@[files[0],files[0]],AresPhotosKindPhoto,NO)==0);
    assert(Submit(@[[root URLByAppendingPathComponent:@"absent.png"]],AresPhotosKindPhoto,NO)==0);
    assert(Submit(@[files[0]],AresPhotosKindVideo,NO)==0);
    NSURL *link=[root URLByAppendingPathComponent:@"link.png"];
    assert([fm createSymbolicLinkAtURL:link withDestinationURL:files[0] error:nil]);
    assert(Submit(@[link],AresPhotosKindPhoto,NO)==0);
    NSUInteger photos=Submit(files,AresPhotosKindPhoto,granted);
    VerifyFixtureVideo(granted?AresFixtureVideoSaved:AresFixtureVideoPermissionDenied,NO);
    if(granted)VerifyFixtureVideo(AresFixtureVideoCancelled,YES);
    NSUInteger videos=granted?1:0;
    for(NSUInteger i=0;i<files.count;i++)assert([[NSData dataWithContentsOfURL:files[i]] isEqual:original[i]]);
    assert([fm removeItemAtURL:root error:nil]);
    return @{@"authorization":granted?@"granted":@"denied",@"requested":@(photos+videos),@"saved":@(photos+videos),
             @"photos":@(photos),@"videos":@(videos),@"source_preserved":@YES,@"shared_writer":@YES,@"rejected_invalid":@4,
             @"video_progress_reported":@(granted),@"video_cancel_before_commit":@(granted)};
}
