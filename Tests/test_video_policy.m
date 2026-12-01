#import <Foundation/Foundation.h>
#import "AresVideoFilePolicy.h"
#import "AresVideoExportFile.h"
#include <assert.h>
#include <stdio.h>
static BOOL Probe(NSURL *url){
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block BOOL result=NO;
    AresProbeVideoFile(url,^(BOOL playable){
        assert(!NSThread.isMainThread);result=playable;dispatch_semaphore_signal(done);
    });
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC))==0);
    return result;
}
static AresVideoExportFile *Stage(NSURL *url,NSURL *root){
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block AresVideoExportFile *result=nil;
    [AresVideoExportFile stageVideoAtURL:url temporaryRoot:root completion:^(AresVideoExportFile *file){
        assert(!NSThread.isMainThread);result=file;dispatch_semaphore_signal(done);
    }];
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC))==0);
    return result;
}
static void TestCancelledStage(NSURL *url,NSURL *root,BOOL preCancelled){
    NSProgress *progress=[NSProgress progressWithTotalUnitCount:1];
    if(preCancelled)[progress cancel];
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block unsigned chunks=0;
    [AresVideoExportFile stageVideoAtURL:url temporaryRoot:root progress:progress didCopy:^(uint64_t copied,uint64_t total){
        assert(!NSThread.isMainThread && copied>0 && copied<total);
        chunks++;[progress cancel];
    } completion:^(AresVideoExportFile *file){
        assert(!NSThread.isMainThread && !file && progress.cancelled);
        dispatch_semaphore_signal(done);
    }];
    assert(dispatch_semaphore_wait(done,dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC))==0);
    assert(chunks==(preCancelled?0:1));
}
void TestVideoPolicy(void){
    for(unsigned flags=0;flags<16;flags++)
        assert(AresVideoExportEligible(!!(flags&1),!!(flags&2),!!(flags&4),!!(flags&8))==(flags==3));
    NSURL *mp4=AresDirectVideoURL(@"https://example.test/clip.MP4?token=sample");
    NSURL *mov=AresDirectVideoURL(@"https://example.test/clip.mov");
    assert(mp4 && mov);
    assert(AresVideoReceivedLengthAllowed(1,-1));
    assert(AresVideoReceivedLengthAllowed(1024,1024));
    assert(AresVideoReceivedLengthAllowed(1073741824,1073741824));
    assert(!AresVideoReceivedLengthAllowed(0,-1));
    assert(!AresVideoReceivedLengthAllowed(-1,-1));
    assert(!AresVideoReceivedLengthAllowed(1073741825,-1));
    assert(!AresVideoReceivedLengthAllowed(1023,1024));
    assert(!AresVideoReceivedLengthAllowed(1025,1024));
    assert(!AresVideoReceivedLengthAllowed(1024,-2));
    assert(!AresVideoReceivedLengthAllowed(1024,0));
    for(NSString *s in @[@"http://example.test/a.mp4",@"https://example.test/a.m3u8",@"https://example.test/a.mpd",@"https://example.test/a.m4s",@"https://user@example.test/a.mp4",@"https://example.test:444/a.mp4",@"https://example.test/a.mp4#x",@"file:///tmp/a.mp4"])
        assert(!AresDirectVideoURL(s));
    for(NSURL *source in @[mp4,mov]){
        NSString *mime=[source isEqual:mp4]?@"video/mp4":@"video/quicktime";
        for(NSNumber *status in @[@200,@206,@301,@401,@403,@404,@429,@500]){
            NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:source statusCode:status.integerValue HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":mime,@"Content-Length":@"1024"}];
            assert(AresVideoResponseAllowed(r,source)==(status.integerValue==200));
            assert(!AresVideoResponseAllowed(r,[source isEqual:mp4]?mov:mp4));
        }
        for(NSDictionary *extra in @[@{@"Content-Encoding":@"gzip"},@{@"Content-Range":@"bytes 0-1023/2048"}]){
            NSMutableDictionary *headers=[@{@"Content-Type":mime,@"Content-Length":@"1024"} mutableCopy];
            [headers addEntriesFromDictionary:extra];
            NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:source statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:headers];
            assert(!AresVideoResponseAllowed(r,source));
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
    // Generated 0.3-second 32x32 black H.264 sample, no account or external data.
    // SHA256 76444251f89451ef8384e54196dea3aea3448184336bde2db1fd989e673452d3.
    NSData *movie=[[NSData alloc] initWithBase64EncodedString:
        @"AAAAIGZ0eXBpc29tAAACAGlzb21pc28yYXZjMW1wNDEAAAM4bW9vdgAAAGxtdmhkAAAAAAAAAAAA"
        @"AAAAAAAD6AAAASwAAQAAAQAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAA"
        @"AABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAgAAAod0cmFrAAAAXHRraGQAAAADAAAA"
        @"AAAAAAAAAAABAAAAAAAAASwAAAAAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAAAAAAA"
        @"AAAAAAAAAABAAAAAACAAAAAgAAAAAAAkZWR0cwAAABxlbHN0AAAAAAAAAAEAAAEsAAAIAAABAAAA"
        @"AAH/bWRpYQAAACBtZGhkAAAAAAAAAAAAAAAAAAAoAAAADABVxAAAAAAALWhkbHIAAAAAAAAAAHZp"
        @"ZGUAAAAAAAAAAAAAAABWaWRlb0hhbmRsZXIAAAABqm1pbmYAAAAUdm1oZAAAAAEAAAAAAAAAAAAA"
        @"ACRkaW5mAAAAHGRyZWYAAAAAAAAAAQAAAAx1cmwgAAAAAQAAAWpzdGJsAAAAvnN0c2QAAAAAAAAA"
        @"AQAAAK5hdmMxAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAACAAIABIAAAASAAAAAAAAAABAAAAAAAA"
        @"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGP//AAAANGF2Y0MBZAAK/+EAF2dkAAqs2UlsBEAA"
        @"AAMAQAAABQPEiWWAAQAGaOvjyyLA/fj4AAAAABBwYXNwAAAAAQAAAAEAAAAUYnRydAAAAAAAAEzg"
        @"AAAFAAAAABhzdHRzAAAAAAAAAAEAAAADAAAEAAAAABRzdHNzAAAAAAAAAAEAAAABAAAAKGN0dHMA"
        @"AAAAAAAAAwAAAAEAAAgAAAAAAQAADAAAAAABAAAEAAAAABxzdHNjAAAAAAAAAAEAAAABAAAAAwAA"
        @"AAEAAAAgc3RzegAAAAAAAAAAAAAAAwAAABgAAAAMAAAADAAAABRzdGNvAAAAAAAAAAEAAANoAAAA"
        @"PXVkdGEAAAA1bWV0YQAAAAAAAAAhaGRscgAAAAAAAAAAbWRpcmFwcGwAAAAAAAAAAAAAAAAIaWxz"
        @"dAAAAAhmcmVlAAAAOG1kYXQAAAAUZYiEAD///vdonwKbXmGqgNdFjv8AAAAIQZoibEN//qsAAAAI"
        @"AZ5BeQ3/TEE="
        options:0];
    assert(movie.length==920);
    NSURL *real=[root URLByAppendingPathComponent:@"generated.mp4"];
    assert([movie writeToURL:real atomically:YES]);
    assert(AresVideoFileStructureAllowed(real));
    assert(Probe(real));
    assert(!Probe(file)); // valid outer boxes but no playable video track
    assert(!Probe(bad));assert(!Probe(link));assert(!Probe(mp4));
    AresVideoExportFile *first=Stage(real,root),*second=Stage(real,root);
    assert(first && second && ![first.fileURL isEqual:second.fileURL]);
    assert([[NSData dataWithContentsOfURL:first.fileURL] isEqualToData:movie]);
    assert([[NSData dataWithContentsOfURL:second.fileURL] isEqualToData:movie]);
    assert(!Stage(file,root));assert(!Stage(bad,root));assert(!Stage(link,root));
    assert(!Stage(mp4,root));assert(!Stage(real,file));
    NSURL *rootLink=[root URLByAppendingPathComponent:@"root-link"];
    assert([fm createSymbolicLinkAtURL:rootLink withDestinationURL:root error:nil]);
    assert(!Stage(real,rootLink));
    NSURL *firstURL=first.fileURL,*secondURL=second.fileURL;
    [first discard];[first discard];
    assert(![fm fileExistsAtPath:firstURL.path] && [fm fileExistsAtPath:secondURL.path]);
    [second discard];assert(![fm fileExistsAtPath:secondURL.path]);
    // Append a valid 128 KiB free box. The worker must stop before the second
    // 64 KiB chunk rather than merely discarding an already completed copy.
    NSMutableData *padded=[movie mutableCopy];
    const unsigned char freeHeader[]={0,2,0,0,'f','r','e','e'};
    [padded appendBytes:freeHeader length:sizeof(freeHeader)];
    [padded increaseLengthBy:128*1024-sizeof(freeHeader)];
    NSURL *large=[root URLByAppendingPathComponent:@"multi-chunk.mp4"];
    assert([padded writeToURL:large atomically:YES] && AresVideoFileStructureAllowed(large));
    TestCancelledStage(large,root,YES);TestCancelledStage(large,root,NO);
    assert([[NSData dataWithContentsOfURL:large] isEqualToData:padded]);
    assert([[NSData dataWithContentsOfURL:real] isEqualToData:movie]);
    for(NSURL *item in [fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:nil])
        assert(![item.lastPathComponent hasPrefix:@"AresVK-video-"]);
    puts("PASS: bounded async video staging, pre/mid-copy cancellation, unique copies, rejection cleanup and original preservation");
    assert([fm removeItemAtURL:root error:nil]);
    puts("PASS: video export eligibility, exact HTTPS source, response status/size/MIME, bounded container structure and asynchronous AVFoundation metadata probe");
}

