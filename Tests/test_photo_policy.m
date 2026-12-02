#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <CoreGraphics/CoreGraphics.h>
#import "AresPhotoFilePolicy.h"
#include <assert.h>
void TestPhotoPolicy(void){
    NSURL *url=[NSURL URLWithString:@"https://example.test/photo"];
    for(NSString *mime in @[@"image/jpeg",@"image/png",@"image/heic"]){
        NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":mime,@"Content-Length":@"1024"}];
        assert(AresPhotoResponseAllowed(r,url));
    }
    for(NSString *mime in @[@"text/html",@"image/gif",@"image/svg+xml",@"application/octet-stream"]){
        NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":mime,@"Content-Length":@"1024"}];
        assert(!AresPhotoResponseAllowed(r,url));
    }
    NSHTTPURLResponse *good=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"image/png",@"Content-Length":@"1024"}];
    assert(!AresPhotoResponseAllowed(good,[NSURL URLWithString:@"https://example.test/other"]));
    for(NSDictionary *extra in @[@{@"Content-Encoding":@"gzip"},@{@"Content-Range":@"bytes 0-1023/2048"}]){
        NSMutableDictionary *headers=[@{@"Content-Type":@"image/png",@"Content-Length":@"1024"} mutableCopy];
        [headers addEntriesFromDictionary:extra];
        NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:headers];
        assert(!AresPhotoResponseAllowed(r,url));
    }
    assert(AresPhotoReceivedLengthAllowed(1024,1024));
    assert(AresPhotoReceivedLengthAllowed(1024,-1));
    assert(!AresPhotoReceivedLengthAllowed(1023,1024));
    assert(!AresPhotoReceivedLengthAllowed(1025,1024));
    assert(!AresPhotoReceivedLengthAllowed(1024,-2));
    assert(!AresPhotoReceivedLengthAllowed(0,-1));
    assert(!AresPhotoReceivedLengthAllowed(AresPhotoFileLimit()+1,-1));
    assert(AresPhotoReceivedLengthAllowed(AresPhotoFileLimit(),AresPhotoFileLimit()));
    NSHTTPURLResponse *huge=[[NSHTTPURLResponse alloc] initWithURL:url statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"image/png",@"Content-Length":@"33554433"}];
    assert(!AresPhotoResponseAllowed(huge,url));
    assert(AresPhotoDimensionsAllowed(6000,4000));assert(!AresPhotoDimensionsAllowed(8192,8192));
    assert(!AresPhotoDimensionsAllowed(8193,1));assert(!AresPhotoDimensionsAllowed(0,1));
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *fm=NSFileManager.defaultManager;assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:nil error:nil]);
    NSURL *file=[root URLByAppendingPathComponent:@"photo.png"];
    CGColorSpaceRef colors=CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx=CGBitmapContextCreate(NULL,2,2,8,8,colors,(CGBitmapInfo)kCGImageAlphaPremultipliedLast);CGColorSpaceRelease(colors);assert(ctx);
    CGContextSetRGBFillColor(ctx,1,0,0,1);CGContextFillRect(ctx,CGRectMake(0,0,2,2));
    CGImageRef image=CGBitmapContextCreateImage(ctx);CGContextRelease(ctx);assert(image);
    CGImageDestinationRef dest=CGImageDestinationCreateWithURL((__bridge CFURLRef)file,CFSTR("public.png"),1,NULL);assert(dest);
    CGImageDestinationAddImage(dest,image,NULL);assert(CGImageDestinationFinalize(dest));CFRelease(dest);CGImageRelease(image);
    assert(AresPhotoFileValid(file,@"image/png"));
    assert(!AresPhotoFileValid(file,@"image/jpeg"));
    NSURL *link=[root URLByAppendingPathComponent:@"link.png"];assert([fm createSymbolicLinkAtURL:link withDestinationURL:file error:nil]);
    assert(!AresPhotoFileValid(link,@"image/png"));
    NSURL *bad=[root URLByAppendingPathComponent:@"bad.png"];assert([@"not a photo" writeToURL:bad atomically:YES encoding:NSUTF8StringEncoding error:nil]);
    assert(!AresPhotoFileValid(bad,@"image/png"));
    assert([fm removeItemAtURL:root error:nil]);
    assert(AresPhotoBatchURLsAllowed(@[url]));
    assert((AresPhotoBatchURLsAllowed(@[url,[NSURL URLWithString:@"https://example.test/other"]])));
    assert((!AresPhotoBatchURLsAllowed(@[url,url])));
    assert(!AresPhotoBatchURLsAllowed(@[]));
    assert(!AresPhotoBatchURLsAllowed(@[@"https://example.test/photo"]));
    assert(!AresPhotoBatchURLsAllowed(@[[NSURL URLWithString:@"http://example.test/photo"]]));
    NSMutableArray *many=[NSMutableArray array];
    for(NSUInteger i=0;i<11;i++)[many addObject:[NSURL URLWithString:[NSString stringWithFormat:@"https://example.test/%lu",(unsigned long)i]]];
    assert(!AresPhotoBatchURLsAllowed(many));[many removeLastObject];assert(AresPhotoBatchURLsAllowed(many));
    assert(AresPhotoBatchCanAppend(0,AresPhotoFileLimit()));
    assert(AresPhotoBatchCanAppend(AresPhotoBatchByteLimit()-1,1));
    assert(!AresPhotoBatchCanAppend(AresPhotoBatchByteLimit(),1));
    assert(!AresPhotoBatchCanAppend(0,AresPhotoFileLimit()+1));
    assert(!AresPhotoBatchCanAppend(0,0));
    assert(!AresPhotoBatchCanAppend(~0ULL,1));
    for(unsigned flags=0;flags<32;flags++)
        assert(AresStoryPhotoPolicy(!!(flags&1),!!(flags&2),!!(flags&4),!!(flags&8),flags&16)==(flags==7));
    for(unsigned bit=0;bit<32;bit++)assert(!AresStoryPhotoPolicy(YES,YES,YES,NO,1u<<bit));
    puts("PASS: story photo eligibility rejects absent access/edit permission, video and all prohibited flags");
    puts("PASS: unique authorized photo URL list, batch count and overflow-safe aggregate byte budget");
    puts("PASS: original photo response MIME/URL/size, real PNG, invalid file, symlink and pixel bounds");
}
