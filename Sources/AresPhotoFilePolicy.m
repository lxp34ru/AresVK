#import "AresPhotoFilePolicy.h"
#import "AresProfilePolicy.h"
#import "AresMediaHTTPPolicy.h"
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
unsigned long long AresPhotoFileLimit(void){return 32ULL*1024*1024;}
NSString *AresPhotoFileExtension(NSString *mime){
    if(![mime isKindOfClass:NSString.class])return nil;
    NSString *s=mime.lowercaseString;
    if([s isEqualToString:@"image/jpeg"])return @"jpg";
    if([s isEqualToString:@"image/png"])return @"png";
    if([s isEqualToString:@"image/heic"])return @"heic";
    return nil;
}
BOOL AresPhotoResponseAllowed(NSHTTPURLResponse *response,NSURL *source){
    if(![response isKindOfClass:NSHTTPURLResponse.class] || response.statusCode!=200 ||
       !AresProfileImageURL(source) || ![response.URL isEqual:source] || !AresPhotoFileExtension(response.MIMEType))return NO;
    if(!AresMediaIdentityResponse(response))return NO;
    long long length=response.expectedContentLength;
    return length==-1 || (length>0 && (unsigned long long)length<=AresPhotoFileLimit());
}
BOOL AresPhotoReceivedLengthAllowed(int64_t received,int64_t declared){
    return AresMediaLengthAllowed(received,declared,AresPhotoFileLimit());
}
BOOL AresPhotoDimensionsAllowed(unsigned long long w,unsigned long long h){
    return w>0 && h>0 && w<=8192 && h<=8192 && w*h<=40000000ULL;
}
BOOL AresPhotoFileValid(NSURL *url,NSString *mime){
    NSNumber *regular=nil,*link=nil,*size=nil;
    if(!url.isFileURL || ![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
       ![url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue ||
       ![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] || !size.unsignedLongLongValue ||
       size.unsignedLongLongValue>AresPhotoFileLimit())return NO;
    NSString *ext=AresPhotoFileExtension(mime);
    if(!ext || ![url.pathExtension.lowercaseString isEqualToString:ext])return NO;
    CGImageSourceRef source=CGImageSourceCreateWithURL((__bridge CFURLRef)url,(__bridge CFDictionaryRef)@{(__bridge NSString *)kCGImageSourceShouldCache:@NO});
    if(!source)return NO;
    BOOL valid=NO;
    if(CGImageSourceGetCount(source)==1 && CGImageSourceGetStatus(source)==kCGImageStatusComplete){
        NSString *identifier=(__bridge NSString *)CGImageSourceGetType(source);
        UTType *type=identifier?[UTType typeWithIdentifier:identifier]:nil;
        UTType *expected=[UTType typeWithFilenameExtension:ext];
        NSDictionary *props=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source,0,NULL));
        NSNumber *w=props[(__bridge NSString *)kCGImagePropertyPixelWidth],*h=props[(__bridge NSString *)kCGImagePropertyPixelHeight];
        if(type && expected && [type conformsToType:expected] && [w isKindOfClass:NSNumber.class] && [h isKindOfClass:NSNumber.class] &&
           AresPhotoDimensionsAllowed(w.unsignedLongLongValue,h.unsignedLongLongValue)){
            // Decode only a tiny validation thumbnail, never a full unbounded bitmap.
            CGImageRef thumb=CGImageSourceCreateThumbnailAtIndex(source,0,(__bridge CFDictionaryRef)@{
                (__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
                (__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@64,
                (__bridge NSString *)kCGImageSourceShouldCacheImmediately:@YES});
            valid=thumb!=NULL && CGImageSourceGetStatusAtIndex(source,0)==kCGImageStatusComplete;
            if(thumb)CGImageRelease(thumb);
        }
    }
    CFRelease(source);return valid;
}

NSUInteger AresPhotoBatchLimit(void){return 10;}
unsigned long long AresPhotoBatchByteLimit(void){return 96ULL*1024*1024;}
BOOL AresPhotoBatchURLsAllowed(NSArray *urls){
    if(![urls isKindOfClass:NSArray.class] || !urls.count || urls.count>AresPhotoBatchLimit())return NO;
    NSMutableSet *seen=[NSMutableSet set];
    for(id item in urls){
        if(![item isKindOfClass:NSURL.class] || !AresProfileImageURL(item) || [seen containsObject:item])return NO;
        [seen addObject:item];
    }
    return YES;
}
BOOL AresPhotoBatchCanAppend(unsigned long long accumulated,unsigned long long next){
    return next>0 && next<=AresPhotoFileLimit() && accumulated<=AresPhotoBatchByteLimit() &&
        next<=AresPhotoBatchByteLimit()-accumulated;
}

BOOL AresStoryPhotoPolicy(BOOL canSee,BOOL canEdit,BOOL hasPhoto,BOOL hasVideo,unsigned prohibitedFlags){
    return canSee && canEdit && hasPhoto && !hasVideo && !prohibitedFlags;
}
