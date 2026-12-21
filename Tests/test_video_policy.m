#import <Foundation/Foundation.h>
#import "AresVideoFilePolicy.h"
#import "AresVideoExportFile.h"
#import "GeneratedVideoFixture.h"
#include <assert.h>
#include <stdio.h>
static long WaitForVideoSemaphore(dispatch_semaphore_t signal,NSTimeInterval seconds){
    if(!NSThread.isMainThread)
        return dispatch_semaphore_wait(signal,dispatch_time(DISPATCH_TIME_NOW,(int64_t)(seconds*NSEC_PER_SEC)));
    // The UIKit fixture runs these assertions on main. Keep its run loop alive
    // while AVFoundation/File Provider performs asynchronous metadata work.
    NSTimeInterval deadline=NSProcessInfo.processInfo.systemUptime+seconds;
    for(;;){
        if(dispatch_semaphore_wait(signal,DISPATCH_TIME_NOW)==0)return 0;
        if(NSProcessInfo.processInfo.systemUptime>=deadline)return 1;
        [NSRunLoop.currentRunLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
}
static BOOL Probe(NSURL *url){
    fprintf(stderr,"Video probe: %s\n",url.lastPathComponent.UTF8String);fflush(stderr);
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block BOOL result=NO;
    AresProbeVideoFileWithDiagnostics(url,^(BOOL playable,NSDictionary *diagnostics){
        assert([diagnostics[@"accepted"] boolValue]==playable && diagnostics[@"reason"] && diagnostics[@"elapsed_ms"]);
        NSSet *allowed=[NSSet setWithArray:@[@"accepted",@"elapsed_ms",@"deadline_exceeded",@"reason",@"key",@"status",@"error_domain",@"error_code",@"playable",@"protected",@"duration_finite",@"duration_positive",@"video_tracks",@"file_structure"]];
        assert([[NSSet setWithArray:diagnostics.allKeys] isSubsetOfSet:allowed]);
        if(!playable){
            NSData *data=[NSJSONSerialization dataWithJSONObject:diagnostics options:NSJSONWritingSortedKeys error:nil];
            fprintf(stderr,"Video probe rejected fixture: %.*s\n",(int)data.length,(const char *)data.bytes);fflush(stderr);
        }
        assert(!NSThread.isMainThread);result=playable;dispatch_semaphore_signal(done);
    });
    assert(WaitForVideoSemaphore(done,15)==0);
    return result;
}
static AresVideoExportFile *Stage(NSURL *url,NSURL *root){
    fprintf(stderr,"Video stage: %s\n",url.lastPathComponent.UTF8String);fflush(stderr);
    dispatch_semaphore_t done=dispatch_semaphore_create(0);
    __block AresVideoExportFile *result=nil;
    __block uint64_t copied=0,total=0;
    NSTimeInterval started=NSProcessInfo.processInfo.systemUptime;
    NSProgress *progress=[NSProgress progressWithTotalUnitCount:1];
    [AresVideoExportFile stageVideoAtURL:url temporaryRoot:root progress:progress didCopy:^(uint64_t count,uint64_t length){
        copied=count;total=length;
    } completion:^(AresVideoExportFile *file){
        if(!file){
            NSNumber *capacity=nil;
            [root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil];
            // Fixture-only diagnostics: no native paths, URLs or account data.
            fprintf(stderr,"Video stage rejected fixture: elapsed_ms=%.1f copied=%llu total=%llu cancelled=%d root_writable=%d source_structure=%d capacity=%s\n",
                    (NSProcessInfo.processInfo.systemUptime-started)*1000,
                    (unsigned long long)copied,(unsigned long long)total,progress.cancelled,
                    [NSFileManager.defaultManager isWritableFileAtPath:root.path],AresVideoFileStructureAllowed(url),
                    capacity?capacity.stringValue.UTF8String:"unavailable");fflush(stderr);
        }
        assert(!NSThread.isMainThread);result=file;dispatch_semaphore_signal(done);
    }];
    assert(WaitForVideoSemaphore(done,15)==0);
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
    assert(WaitForVideoSemaphore(done,15)==0);
    assert(chunks==(preCancelled?0:1));
}
static void TestProbeDeadline(void){
    // Deterministic work and cleanup block independently. The deadline must
    // still deliver failure, and a late successful callback must be ignored.
    dispatch_semaphore_t entered=dispatch_semaphore_create(0),release=dispatch_semaphore_create(0);
    dispatch_semaphore_t cleaned=dispatch_semaphore_create(0),releaseCleanup=dispatch_semaphore_create(0);
    dispatch_semaphore_t delivered=dispatch_semaphore_create(0),late=dispatch_semaphore_create(0);
    AresRunVideoProbeDeadline(0.5,^(BOOL (^pending)(void),void (^finish)(BOOL),void (^registerCleanup)(dispatch_block_t)){
        assert(!NSThread.isMainThread);
        registerCleanup(^{dispatch_semaphore_signal(cleaned);assert(dispatch_semaphore_wait(releaseCleanup,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);});
        dispatch_semaphore_signal(entered);
        assert(dispatch_semaphore_wait(release,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);
        assert(!pending());finish(YES);dispatch_semaphore_signal(late);
    },^(BOOL result){assert(!NSThread.isMainThread && !result);dispatch_semaphore_signal(delivered);});
    assert(dispatch_semaphore_wait(entered,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);
    assert(dispatch_semaphore_wait(delivered,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);
    assert(dispatch_semaphore_wait(cleaned,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);
    dispatch_semaphore_signal(release);dispatch_semaphore_signal(releaseCleanup);
    assert(dispatch_semaphore_wait(late,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);
    assert(dispatch_semaphore_wait(delivered,DISPATCH_TIME_NOW)!=0);
    AresRunVideoProbeDeadline(5,^(BOOL (^pending)(void),void (^finish)(BOOL),void (^registerCleanup)(dispatch_block_t)){
        assert(pending());finish(YES);finish(NO);
    },^(BOOL result){assert(result);dispatch_semaphore_signal(delivered);});
    assert(dispatch_semaphore_wait(delivered,dispatch_time(DISPATCH_TIME_NOW,6*NSEC_PER_SEC))==0);
    assert(dispatch_semaphore_wait(delivered,DISPATCH_TIME_NOW)!=0);
    puts("PASS: probe deadline independent of blocked worker and cleanup; late completion rejected");
}
void TestVideoPolicy(void){
    TestProbeDeadline();
    for(unsigned flags=0;flags<16;flags++)
        assert(AresVideoExportEligible(!!(flags&1),!!(flags&2),!!(flags&4),!!(flags&8))==(flags==3));
    NSURL *mp4=AresDirectVideoURL(@"https://example.test/clip.MP4?token=sample");
    NSURL *mov=AresDirectVideoURL(@"https://example.test/clip.mov");
    assert(mp4 && mov);
    NSURL *low=AresDirectVideoURL(@"https://example.test/clip-360.mp4");
    NSURL *high=AresDirectVideoURL(@"https://example.test/clip-1080.mp4");
    assert([AresDirectVideoSourceFromFiles(@{@"mp4_360":low.absoluteString,@"mp4_1080":high.absoluteString}) isEqual:high]);
    assert([AresDirectVideoSourceFromFiles(@{@"mp4_720":@"https://example.test/playlist.m3u8",@"mp4_360":low}) isEqual:low]);
    for(id invalid in @[@[],@{},@"https://example.test/clip.mp4",@{@"hls":low},@{@"mp4_720":mov},
                        @{@"mp4_1080":@42},@{@"mp4_720":@"http://example.test/clip.mp4"}])
        assert(!AresDirectVideoSourceFromFiles(invalid));
    NSMutableDictionary *oversized=[NSMutableDictionary dictionary];
    for(NSUInteger i=0;i<33;i++)oversized[@(i).stringValue]=low;
    oversized[@"mp4_720"]=high;
    assert(!AresDirectVideoSourceFromFiles(oversized));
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
    NSData *movie=AresGeneratedH264Fixture();
    NSURL *real=[root URLByAppendingPathComponent:@"generated.mp4"];
    assert([movie writeToURL:real atomically:YES]);
    assert(AresVideoFileStructureAllowed(real));
    assert(Probe(real));
    assert(!Probe(file)); // valid outer boxes but no playable video track
    assert(!Probe(bad));assert(!Probe(link));assert(!Probe(mp4));
    AresVideoExportFile *first=Stage(real,root),*second=Stage(real,root);
    assert(first && "First valid video stage must succeed");
    assert(second && "Second valid video stage must succeed");
    assert(![first.fileURL isEqual:second.fileURL] && "Staged videos must have unique paths");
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

