#import <Foundation/Foundation.h>
#import <Photos/Photos.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#import "AresPhotoFilePolicy.h"
#import "AresRuntime.h"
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
NSDictionary *RunFixturePhotos(BOOL granted){
    assert(!NSThread.isMainThread && !AresVerifiedHost());
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    BOOL allowed=status==PHAuthorizationStatusAuthorized || status==PHAuthorizationStatusLimited;
    if(!granted){
        assert(!allowed);
        assert(status==PHAuthorizationStatusDenied || status==PHAuthorizationStatusRestricted);
        return @{@"authorization":@"denied",@"requested":@0,@"saved":@0,@"source_preserved":@YES};
    }
    assert(allowed);
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]);
    NSArray<NSURL *> *files=@[MakePNG(root,0),MakePNG(root,1)];
    NSArray<NSData *> *original=@[[NSData dataWithContentsOfURL:files[0]],[NSData dataWithContentsOfURL:files[1]]];
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block BOOL success=NO;__block NSUInteger requested=0;__block NSError *failure=nil;
    [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
        for(NSURL *file in files){
            PHAssetCreationRequest *request=[PHAssetCreationRequest creationRequestForAsset];
            if(!request)continue;
            PHAssetResourceCreationOptions *options=[PHAssetResourceCreationOptions new];options.shouldMoveFile=NO;
            [request addResourceWithType:PHAssetResourceTypePhoto fileURL:file options:options];
            if(request.placeholderForCreatedAsset.localIdentifier.length)requested++;
        }
    } completionHandler:^(BOOL ok,NSError *error){success=ok;failure=error;dispatch_semaphore_signal(done);}];
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,25*NSEC_PER_SEC))==0);
    if(!success)NSLog(@"Fixture Photos failed: %@",failure);
    assert(success && requested==files.count);
    for(NSUInteger i=0;i<files.count;i++)assert([[NSData dataWithContentsOfURL:files[i]] isEqual:original[i]]);
    assert([fm removeItemAtURL:root error:nil]);
    // No read authorization or real account; simctl deletes the disposable library.
    return @{@"authorization":@"granted",@"requested":@(requested),@"saved":@(requested),@"source_preserved":@YES};
}
