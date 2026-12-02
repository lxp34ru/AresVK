#import <Foundation/Foundation.h>
#import "AresAudioExportFile.h"
#include <assert.h>
#include <stdint.h>
static void U16(NSMutableData *d,uint16_t v){uint8_t b[]={v&255,v>>8};[d appendBytes:b length:2];}
static void U32(NSMutableData *d,uint32_t v){uint8_t b[]={v&255,(v>>8)&255,(v>>16)&255,v>>24};[d appendBytes:b length:4];}
static NSData *WaveWithBytes(uint32_t count){
    NSMutableData *d=[NSMutableData data];
    [d appendBytes:"RIFF" length:4];U32(d,count+36);[d appendBytes:"WAVEfmt " length:8];
    U32(d,16);U16(d,1);U16(d,1);U32(d,8000);U32(d,16000);U16(d,2);U16(d,16);
    [d appendBytes:"data" length:4];U32(d,count);[d increaseLengthBy:count];return d;
}
static NSData *Wave(void){return WaveWithBytes(1600);}
void TestAudioExport(void){
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:nil error:nil]);
    NSURL *source=[root URLByAppendingPathComponent:@"test.wav"];assert([Wave() writeToURL:source atomically:YES]);
    AresAudioExportFile *a=[AresAudioExportFile stageAudioAtURL:source trackName:@"../../Artist / Track" temporaryRoot:root error:nil];
    assert(a && [a.fileURL.pathExtension isEqual:@"wav"] && ![a.fileURL.lastPathComponent containsString:@"/"]);
    assert([[NSData dataWithContentsOfURL:a.fileURL] isEqualToData:Wave()]);
    AresAudioExportFile *b=[AresAudioExportFile stageAudioAtURL:source trackName:nil temporaryRoot:root error:nil];
    assert(b && ![a.fileURL isEqual:b.fileURL]);
    NSURL *bad=[root URLByAppendingPathComponent:@"broken.wav"];assert([@"bad" writeToURL:bad atomically:YES encoding:NSUTF8StringEncoding error:nil]);
    assert(![AresAudioExportFile stageAudioAtURL:bad trackName:nil temporaryRoot:root error:nil]);
    NSURL *link=[root URLByAppendingPathComponent:@"link.wav"];assert([fm createSymbolicLinkAtURL:link withDestinationURL:source error:nil]);
    assert(![AresAudioExportFile stageAudioAtURL:link trackName:nil temporaryRoot:root error:nil]);
    // Real multi-chunk copy, exact kind and deterministic cancellation.
    NSData *longWave=WaveWithBytes(192*1024);
    NSURL *large=[root URLByAppendingPathComponent:@"large.wav"];
    assert([longWave writeToURL:large atomically:YES]);
    for(unsigned k=0;k<3;k++){
        NSProgress *p=[NSProgress progressWithTotalUnitCount:1];
        __block NSUInteger callbacks=0;
        AresAudioExportFile *staged=[AresAudioExportFile stageAudioAtURL:large trackName:nil temporaryRoot:root kind:(AresAudioKind)k progress:p didCopy:^(uint64_t copied,uint64_t total){
            callbacks++;assert(copied<=total && total==longWave.length);
        } error:nil];
        assert(staged && callbacks>=3 && [[NSData dataWithContentsOfURL:staged.fileURL] isEqualToData:longWave]);
        [staged discard];
    }
    for(unsigned pre=0;pre<2;pre++){
        NSProgress *p=[NSProgress progressWithTotalUnitCount:1];
        if(pre)[p cancel];
        __block NSUInteger callbacks=0;
        assert(![AresAudioExportFile stageAudioAtURL:large trackName:nil temporaryRoot:root kind:AresAudioKindVoice progress:p didCopy:^(uint64_t copied,uint64_t total){
            assert(copied>0 && copied<total);callbacks++;[p cancel];
        } error:nil]);
        assert(callbacks==(pre?0:1));
        assert([[NSData dataWithContentsOfURL:large] isEqualToData:longWave]);
    }
    // A same-size or growing source must not silently become an export.
    NSProgress *mutation=[NSProgress progressWithTotalUnitCount:1];
    __block BOOL changed=NO;
    assert(![AresAudioExportFile stageAudioAtURL:large trackName:nil temporaryRoot:root kind:AresAudioKindVoice progress:mutation didCopy:^(uint64_t copied,uint64_t total){
        if(changed)return;changed=YES;
        NSFileHandle *handle=[NSFileHandle fileHandleForWritingAtPath:large.path];assert(handle);
        [handle seekToEndOfFile];[handle writeData:[NSData dataWithBytes:"x" length:1]];[handle closeFile];
    } error:nil]);
    assert(changed);
    assert([longWave writeToURL:large atomically:YES]);
    assert(![AresAudioExportFile stageAudioAtURL:source trackName:nil temporaryRoot:root kind:(AresAudioKind)99 progress:[NSProgress progressWithTotalUnitCount:1] didCopy:nil error:nil]);
    [a discard];[a discard];assert(![fm fileExistsAtPath:a.fileURL.path]);
    assert([fm fileExistsAtPath:b.fileURL.path]);[b discard];
    assert([fm fileExistsAtPath:source.path]);
    @autoreleasepool{
        AresAudioExportFile *c=[AresAudioExportFile stageAudioAtURL:source trackName:@"Track" temporaryRoot:root error:nil];
        assert(c);assert([fm fileExistsAtPath:c.fileURL.path]);
    }
    for(NSURL *url in [fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:nil])
        assert(![url.lastPathComponent hasPrefix:@"AresVK-export-"]);
    assert([fm removeItemAtURL:root error:nil]);
    puts("PASS: transient audio copy, safe name, validation, cancellation cleanup, source preservation; no library");
}
