#import <Foundation/Foundation.h>
#import "AresAudioStore.h"
#include <assert.h>
#include <stdint.h>
static void U16(NSMutableData *d,uint16_t v){uint8_t b[]={v&255,v>>8};[d appendBytes:b length:2];}
static void U32(NSMutableData *d,uint32_t v){uint8_t b[]={v&255,(v>>8)&255,(v>>16)&255,v>>24};[d appendBytes:b length:4];}
static NSData *Wave(void){
    // 0.1 second of valid mono PCM audio, not any third-party audio content.
    NSMutableData *d=[NSMutableData data];uint32_t count=1600;
    [d appendBytes:"RIFF" length:4];U32(d,count+36);[d appendBytes:"WAVEfmt " length:8];
    U32(d,16);U16(d,1);U16(d,1);U32(d,8000);U32(d,16000);U16(d,2);U16(d,16);
    [d appendBytes:"data" length:4];U32(d,count);[d increaseLengthBy:count];return d;
}
void TestAudioStore(void){
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:nil error:nil]);
    NSURL *src=[root URLByAppendingPathComponent:@"test.wav"];
    assert([Wave() writeToURL:src atomically:YES]);
    NSURL *dir=[root URLByAppendingPathComponent:@"Own" isDirectory:YES];AresAudioStore *store=[[AresAudioStore alloc] initWithDirectory:dir];
    assert([store items:nil].count==0);
    NSURL *a=[store importAudio:src error:nil],*b=[store importAudio:src error:nil];
    assert(a && b && ![a isEqual:b] && [store items:nil].count==2);
    assert([[NSData dataWithContentsOfURL:a] isEqualToData:Wave()]);
    NSURL *bad=[root URLByAppendingPathComponent:@"broken.wav"];assert([@"invalid" writeToURL:bad atomically:YES encoding:NSUTF8StringEncoding error:nil]);
    assert(![store importAudio:bad error:nil]);
    NSURL *link=[root URLByAppendingPathComponent:@"link.wav"];assert([fm createSymbolicLinkAtURL:link withDestinationURL:src error:nil]);
    assert(![store importAudio:link error:nil]);
    assert(![store removeAudio:src error:nil]);assert([fm fileExistsAtPath:src.path]);
    assert([store removeAudio:a error:nil]);assert(![fm fileExistsAtPath:a.path]);
    assert(![store removeAudio:a error:nil]);assert([store items:nil].count==1);
    AresAudioStore *reopened=[[AresAudioStore alloc] initWithDirectory:dir];assert([reopened items:nil].count==1);
    assert([reopened removeAudio:b error:nil]);assert([reopened items:nil].count==0);
    assert([fm fileExistsAtPath:src.path]);assert([fm removeItemAtURL:root error:nil]);
    puts("PASS: audio import, duplicates, byte identity, corrupt and symlink rejection, persistent list, isolated deletion");
}
