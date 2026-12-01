#import "AresAudioExportFile.h"
#import "AresDirectAudioPolicy.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <AVFoundation/AVFoundation.h>
#include <math.h>

static NSString *const Domain=@"AresVK.AudioExport";
static const unsigned long long MaxBytes=512ULL*1024*1024;
static BOOL Fail(NSError **error,NSInteger code,NSString *message){
    if(error)*error=[NSError errorWithDomain:Domain code:code userInfo:@{NSLocalizedDescriptionKey:message}];
    return NO;
}
static BOOL ValidFile(NSURL *url,unsigned long long *bytes){
    NSNumber *regular=nil,*link=nil,*size=nil;
    if(!url.isFileURL ||
       ![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
       ![url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue ||
       ![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] ||
       !size.unsignedLongLongValue || size.unsignedLongLongValue>MaxBytes)return NO;
    UTType *type=[UTType typeWithFilenameExtension:url.pathExtension];
    if(![type conformsToType:UTTypeAudio])return NO;
    if(bytes)*bytes=size.unsignedLongLongValue;return YES;
}
static NSString *SafeStem(NSString *name){
    NSMutableCharacterSet *invalid=[NSCharacterSet.controlCharacterSet mutableCopy];
    [invalid addCharactersInString:@"/\\:*?\"<>|"];
    NSString *clean=[[name componentsSeparatedByCharactersInSet:invalid] componentsJoinedByString:@"-"];
    clean=[clean stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    clean=[clean stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@". "]];
    if(!clean.length)clean=@"Аудиозапись";
    // Limit UTF-8 bytes, not UTF-16 code units; keep whole grapheme clusters.
    __block NSMutableString *out=[NSMutableString string];
    [clean enumerateSubstringsInRange:NSMakeRange(0,clean.length) options:NSStringEnumerationByComposedCharacterSequences usingBlock:^(NSString *part,NSRange r,NSRange enclosing,BOOL *stop){
        (void)r;(void)enclosing;
        if([out lengthOfBytesUsingEncoding:NSUTF8StringEncoding]+[part lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>160){*stop=YES;return;}
        [out appendString:part];
    }];
    return out.length?[out copy]:@"Аудиозапись";
}
@interface AresAudioExportFile()
@property(nonatomic,strong,readwrite) NSURL *fileURL;
@property(nonatomic,strong) NSURL *ownedDirectory;
@end
@implementation AresAudioExportFile
+ (instancetype)stageAudioAtURL:(NSURL *)source trackName:(NSString *)trackName temporaryRoot:(NSURL *)root error:(NSError **)error{
    BOOL scoped=[source startAccessingSecurityScopedResource];
    AresAudioExportFile *result=[self stageScoped:source trackName:trackName temporaryRoot:root error:error];
    if(scoped)[source stopAccessingSecurityScopedResource];return result;
}
+ (instancetype)stageScoped:(NSURL *)source trackName:(NSString *)trackName temporaryRoot:(NSURL *)root error:(NSError **)error{
    unsigned long long size=0;
    if(!ValidFile(source,&size)){Fail(error,1,@"Аудиофайл недоступен, повреждён или слишком велик.");return nil;}
    NSNumber *directory=nil,*link=nil;
    if(!root.isFileURL || ![root getResourceValue:&directory forKey:NSURLIsDirectoryKey error:nil] || !directory.boolValue ||
       ![root getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue){
        Fail(error,2,@"Временная папка недоступна.");return nil;
    }
    NSFileManager *fm=NSFileManager.defaultManager;
    // The existing completed source remains intact; check capacity before copying.
    NSNumber *capacity=nil;
    if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] &&
       capacity && !AresAudioCapacityEnough(capacity.unsignedLongLongValue,size,1)){
        Fail(error,6,@"Недостаточно свободного места для временной копии.");return nil;
    }
    NSURL *dir=[root URLByAppendingPathComponent:[@"AresVK-export-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
    if(![fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:nil error:error])return nil;
    NSString *ext=source.pathExtension.lowercaseString;
    if(ext.length>12 || [ext rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet.invertedSet].location!=NSNotFound){
        [fm removeItemAtURL:dir error:nil];Fail(error,1,@"Неподдерживаемое расширение аудио.");return nil;
    }
    NSString *stem=trackName.length?trackName:source.lastPathComponent.stringByDeletingPathExtension;
    NSURL *dest=[dir URLByAppendingPathComponent:[SafeStem(stem) stringByAppendingPathExtension:ext] isDirectory:NO];
    BOOL ok=[fm copyItemAtURL:source toURL:dest error:error];unsigned long long copied=0;
    if(ok && (!ValidFile(dest,&copied) || copied!=size))ok=Fail(error,3,@"Аудиофайл скопирован не полностью.");
    if(ok){
        AVAudioPlayer *probe=[[AVAudioPlayer alloc] initWithContentsOfURL:dest error:nil];
        if(!probe || !isfinite(probe.duration) || probe.duration<=0)ok=Fail(error,4,@"Не удалось открыть готовый аудиофайл.");
    }
    if(!ok){[fm removeItemAtURL:dir error:nil];return nil;}
    AresAudioExportFile *result=[self new];result.ownedDirectory=dir;result.fileURL=dest;return result;
}
- (void)discard{
    @synchronized(self){
        NSURL *dir=self.ownedDirectory;if(!dir)return;
        self.ownedDirectory=nil;[NSFileManager.defaultManager removeItemAtURL:dir error:nil];
    }
}
- (void)dealloc{[self discard];}
@end
