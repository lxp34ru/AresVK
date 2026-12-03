#import "AresLocalImage.h"
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include "AresBoundedReadCore.h"

NSData *AresReadLocalPNG(NSURL *url,NSUInteger maximumSide,NSUInteger maximumOutput){
    if(!url.isFileURL || !maximumSide || maximumSide>1024 || !maximumOutput || maximumOutput>5*1024*1024)return nil;
    NSMutableData *source=[NSMutableData dataWithLength:8*1024*1024];
    BOOL scoped=[url startAccessingSecurityScopedResource];
    size_t bytes=AresReadBoundedPath(url.fileSystemRepresentation,source.mutableBytes,source.length);
    if(scoped)[url stopAccessingSecurityScopedResource];
    if(!bytes)return nil;
    source.length=bytes;
    CGImageSourceRef imageSource=CGImageSourceCreateWithData((__bridge CFDataRef)source,
        (__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceShouldCache:@NO});
    if(!imageSource)return nil;
    NSDictionary *properties=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(imageSource,0,NULL));
    NSUInteger width=[properties[(__bridge NSString *)kCGImagePropertyPixelWidth] unsignedIntegerValue];
    NSUInteger height=[properties[(__bridge NSString *)kCGImagePropertyPixelHeight] unsignedIntegerValue];
    CGImageRef image=NULL;
    if(CGImageSourceGetCount(imageSource)==1 && width && height && width<=4096 && height<=4096){
        image=CGImageSourceCreateThumbnailAtIndex(imageSource,0,(__bridge CFDictionaryRef)@{
            (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
            (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,
            (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@(maximumSide)});
    }
    CFRelease(imageSource);
    if(!image)return nil;
    NSMutableData *png=[NSMutableData data];
    CGImageDestinationRef destination=CGImageDestinationCreateWithData((__bridge CFMutableDataRef)png,
        (__bridge CFStringRef)UTTypePNG.identifier,1,NULL);
    BOOL ready=NO;
    if(destination){
        CGImageDestinationAddImage(destination,image,NULL);
        ready=CGImageDestinationFinalize(destination);
        CFRelease(destination);
    }
    CGImageRelease(image);
    return ready && png.length && png.length<=maximumOutput?[png copy]:nil;
}
