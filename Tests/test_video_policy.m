#import <Foundation/Foundation.h>
#import "AresVideoFilePolicy.h"
#include <assert.h>
#include <stdio.h>
void TestVideoPolicy(void){
    for(unsigned flags=0;flags<16;flags++)
        assert(AresVideoExportEligible(!!(flags&1),!!(flags&2),!!(flags&4),!!(flags&8))==(flags==3));
    NSURL *mp4=AresDirectVideoURL(@"https://example.test/clip.MP4?token=sample");
    NSURL *mov=AresDirectVideoURL(@"https://example.test/clip.mov");
    assert(mp4 && mov);
    for(NSString *s in @[@"http://example.test/a.mp4",@"https://example.test/a.m3u8",@"https://example.test/a.mpd",@"https://example.test/a.m4s",@"https://user@example.test/a.mp4",@"https://example.test:444/a.mp4",@"https://example.test/a.mp4#x",@"file:///tmp/a.mp4"])
        assert(!AresDirectVideoURL(s));
    for(NSURL *source in @[mp4,mov]){
        NSString *mime=[source isEqual:mp4]?@"video/mp4":@"video/quicktime";
        for(NSNumber *status in @[@200,@206,@301,@401,@403,@404,@429,@500]){
            NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:source statusCode:status.integerValue HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":mime,@"Content-Length":@"1024"}];
            assert(AresVideoResponseAllowed(r,source)==(status.integerValue==200));
            assert(!AresVideoResponseAllowed(r,[source isEqual:mp4]?mov:mp4));
        }
        for(NSString *bad in @[@"text/html",@"application/octet-stream",@"application/vnd.apple.mpegurl",@"video/webm"]){
            NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:source statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":bad,@"Content-Length":@"1024"}];
            assert(!AresVideoResponseAllowed(r,source));
        }
        for(NSString *length in @[@"0",@"1073741825"]){
            NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:source statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":mime,@"Content-Length":length}];
            assert(!AresVideoResponseAllowed(r,source));
        }
    }
    // A structural fixture only, deliberately not a decodable movie.
    const unsigned char boxes[]={0,0,0,16,'f','t','y','p','i','s','o','m',0,0,0,0,
       0,0,0,16,'m','o','o','v',0,0,0,0,0,0,0,0,0,0,0,16,'m','d','a','t',0,0,0,0,0,0,0,0};
    NSData *data=[NSData dataWithBytes:boxes length:sizeof(boxes)];
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *fm=NSFileManager.defaultManager;
    assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:nil error:nil]);
    NSURL *file=[root URLByAppendingPathComponent:@"test.mp4"];
    assert([data writeToURL:file atomically:YES]);assert(AresVideoFileStructureAllowed(file));
    NSURL *link=[root URLByAppendingPathComponent:@"link.mp4"];
    assert([fm createSymbolicLinkAtURL:link withDestinationURL:file error:nil]);assert(!AresVideoFileStructureAllowed(link));
    NSURL *bad=[root URLByAppendingPathComponent:@"bad.mov"];
    assert([[data subdataWithRange:NSMakeRange(0,data.length-1)] writeToURL:bad atomically:YES]);assert(!AresVideoFileStructureAllowed(bad));
    assert(!AresVideoFileStructureAllowed(root));assert(!AresVideoFileStructureAllowed(mp4));
    assert([fm removeItemAtURL:root error:nil]);
    puts("PASS: video export eligibility, exact HTTPS source, response status/size/MIME and bounded local container structure");
}
