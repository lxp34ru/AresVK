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
// Generated data used only by the separately compiled test executables.
NSData *AresFixtureWave(void){return Wave();}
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
    // Generated 0.25 s mono tone, libopus via FFmpeg. No VK media.
    NSData *opus=[[NSData alloc] initWithBase64EncodedString:@"T2dnUwACAAAAAAAAAABBcjcfAAAAAApkZ6EBE09wdXNIZWFkAQE4AYC7AAAAAABPZ2dTAAAAAAAAAAAAAEFyNx8BAAAA8GgdswE9T3B1c1RhZ3MMAAAATGF2ZjYxLjcuMTAzAQAAAB0AAABlbmNvZGVyPUxhdmM2MS4xOS4xMDEgbGlib3B1c09nZ1MABBgwAAAAAAAAQXI3HwIAAAAMcEF6DTMtKCkhKCwrIjErMClIgi63bFa39AAB5c2d7Rqm6QXqFZBnYqQLkptcTJU3EEPryGUs8PyDMNiH21kInX4kEqBIpIhXrJiFA1wmCZPn0jAIBRG9gFmHyICwK0fsWCaKq82dGUl2s6aTevgoephInBtSUUUArOMPxbifySZ8fLu402Ur1ZxYYDbUSiBnzd+/zyuvbFvZSJwbUlbOH+oRQROwZGn/HVtWAJUlLQKPhrgiyVbOuXsxbTnlNTufSbBInBufdZz8STO/Qf+3kP8asY+xSkakHHCcLQpPNQD2DkRInBtXS922lJqG9PpxEO58UDjWSVRn7THimfOpxr1Dmke/kk9FHE5XSJwbn3Wc/EXvXxQ7fA9fFyfzH56gErg5qK9INHOKXrX/d+072NroYnsw4sBInBtST9nJoUiBzUAeiPYnWRMmjFWnJyhJxEMT+4hthjxewiBruXXa0MrASJwbUlbOH+oQ7gLKV7hTYZY1LUcX7zIpyy7PGiDwCqFPQEicG1G0HL+mdNJV7LfVTXj6y88gUTPcwHPv+I9WXA0NPKkcQPOVKoFUZ2z9+IKAeKBInBtXZtpRi4YvwMpqeTHPEZPwZ3Hc+1nDfznqpruZTd67Y6tj0bkaQweYSJwbUbQcv6i3+r3NePUdDjqGOrsUOGNcgELLFxWN/hS3NG2Z1r9xX6p91RnofgZ4SJ2tQJcB/depVU9II2scbEhVkxSyBXocxCm9AEyuN3F2BkxGHWzQEMI=" options:0];
    assert(opus.length==728);
    for(NSString *ext in @[@"opus",@"ogg"]){
        NSURL *voice=[root URLByAppendingPathComponent:[@"voice" stringByAppendingPathExtension:ext]];
        assert([opus writeToURL:voice atomically:YES]);
        AresAudioExportFile *v=[AresAudioExportFile stageAudioAtURL:voice trackName:@"Голосовое сообщение" temporaryRoot:root kind:AresAudioKindVoice progress:[NSProgress progressWithTotalUnitCount:1] didCopy:nil error:nil];
        assert(v && [[NSData dataWithContentsOfURL:v.fileURL] isEqualToData:opus]);[v discard];
        NSMutableData *damaged=[opus mutableCopy];((unsigned char *)damaged.mutableBytes)[damaged.length-1]^=1;
        assert([damaged writeToURL:voice atomically:YES]);
        assert(![AresAudioExportFile stageAudioAtURL:voice trackName:nil temporaryRoot:root kind:AresAudioKindVoice progress:[NSProgress progressWithTotalUnitCount:1] didCopy:nil error:nil]);
        assert([[NSData dataWithContentsOfURL:voice] isEqualToData:damaged]);
    }
    puts("PASS: real generated Ogg Opus voice file export and damaged-container rejection");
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
