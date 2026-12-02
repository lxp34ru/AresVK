#import <Foundation/Foundation.h>
#import <Photos/Photos.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#import "AresPhotoFilePolicy.h"
#import "AresRuntime.h"
#import "AresPhotosCommit.h"
#import "AresVideoExportFile.h"
#import "../GeneratedVideoFixture.h"
#include <assert.h>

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
    NSData *movie=AresGeneratedH264Fixture();
    NSURL *video=[root URLByAppendingPathComponent:@"fixture.mp4"];assert([movie writeToURL:video atomically:YES]);
    dispatch_semaphore_t stagedDone=dispatch_semaphore_create(0);
    __block AresVideoExportFile *stage=nil;
    [AresVideoExportFile stageVideoAtURL:video temporaryRoot:root completion:^(AresVideoExportFile *value){stage=value;dispatch_semaphore_signal(stagedDone);}];
    assert(dispatch_semaphore_wait(stagedDone,dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC))==0 && stage);
    // Duplicate, missing, wrong-kind and symlink inputs must never submit a
    // transaction, even when add-only permission is granted.
    assert(Submit(@[files[0],files[0]],AresPhotosKindPhoto,NO)==0);
    assert(Submit(@[[root URLByAppendingPathComponent:@"absent.png"]],AresPhotosKindPhoto,NO)==0);
    assert(Submit(@[files[0]],AresPhotosKindVideo,NO)==0);
    NSURL *link=[root URLByAppendingPathComponent:@"link.png"];
    assert([fm createSymbolicLinkAtURL:link withDestinationURL:files[0] error:nil]);
    assert(Submit(@[link],AresPhotosKindPhoto,NO)==0);
    NSUInteger photos=Submit(files,AresPhotosKindPhoto,granted);
    NSUInteger videos=Submit(@[stage.fileURL],AresPhotosKindVideo,granted);
    for(NSUInteger i=0;i<files.count;i++)assert([[NSData dataWithContentsOfURL:files[i]] isEqual:original[i]]);
    assert([[NSData dataWithContentsOfURL:stage.fileURL] isEqual:movie]);
    assert([[NSData dataWithContentsOfURL:video] isEqual:movie]);
    [stage discard];assert(![fm fileExistsAtPath:stage.fileURL.path]);
    assert([fm removeItemAtURL:root error:nil]);
    return @{@"authorization":granted?@"granted":@"denied",@"requested":@(photos+videos),@"saved":@(photos+videos),
             @"photos":@(photos),@"videos":@(videos),@"source_preserved":@YES,@"shared_writer":@YES,@"rejected_invalid":@4};
}
