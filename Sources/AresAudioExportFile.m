#import "AresAudioExportFile.h"
#import "AresDirectAudioPolicy.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <AVFoundation/AVFoundation.h>
#include <math.h>
#import "AresBoundedCopy.h"
#include "AresOggOpus.h"
#include "AresTransferBudget.h"

static NSString *const Domain=@"AresVK.AudioExport";
static BOOL Fail(NSError **error,NSInteger code,NSString *message){
    if(error)*error=[NSError errorWithDomain:Domain code:code userInfo:@{NSLocalizedDescriptionKey:message}];
    return NO;
}
static BOOL VoiceOgg(AresAudioKind kind,NSString *ext){
    return kind==AresAudioKindVoice && ([ext.lowercaseString isEqualToString:@"ogg"] || [ext.lowercaseString isEqualToString:@"opus"]);
}
static bool ReadOgg(void *context,uint64_t offset,unsigned char *bytes,size_t count){
    int fd=*(int *)context;size_t got=0;
    while(got<count){
        ssize_t n=pread(fd,bytes+got,count-got,(off_t)(offset+got));
        if(n<0 && errno==EINTR)continue;
        if(n<=0)return false;got+=(size_t)n;
    }
    return true;
}
static BOOL ValidOgg(NSURL *url){
    const char *path=url.fileSystemRepresentation;
    int fd=path?open(path,O_RDONLY|O_NOFOLLOW|O_NONBLOCK):-1;
    if(fd<0)return NO;
    struct stat before,after;
    BOOL valid=fstat(fd,&before)==0 && S_ISREG(before.st_mode) && before.st_size>0 &&
        AresOggOpusAllowed((uint64_t)before.st_size,ReadOgg,&fd);
    if(valid)valid=fstat(fd,&after)==0 && before.st_size==after.st_size &&
        before.st_mtimespec.tv_sec==after.st_mtimespec.tv_sec && before.st_mtimespec.tv_nsec==after.st_mtimespec.tv_nsec &&
        before.st_ctimespec.tv_sec==after.st_ctimespec.tv_sec && before.st_ctimespec.tv_nsec==after.st_ctimespec.tv_nsec;
    close(fd);return valid;
}
static BOOL ValidFile(NSURL *url,AresAudioKind kind,unsigned long long limit,unsigned long long *bytes){
    NSNumber *regular=nil,*link=nil,*size=nil;
    if(!url.isFileURL ||
       ![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
       ![url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue ||
       ![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] ||
       !size.unsignedLongLongValue || size.unsignedLongLongValue>limit)return NO;
    UTType *type=[UTType typeWithFilenameExtension:url.pathExtension];
    if(!VoiceOgg(kind,url.pathExtension) && ![type conformsToType:UTTypeAudio])return NO;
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
    return [self stageAudioAtURL:source trackName:trackName temporaryRoot:root kind:AresAudioKindMusic
        progress:[NSProgress progressWithTotalUnitCount:1] didCopy:nil error:error];
}
+ (instancetype)stageAudioAtURL:(NSURL *)source trackName:(NSString *)trackName temporaryRoot:(NSURL *)root
    kind:(AresAudioKind)kind progress:(NSProgress *)progress didCopy:(void (^)(uint64_t,uint64_t))didCopy error:(NSError **)error{
    if(![source isKindOfClass:NSURL.class] || ![root isKindOfClass:NSURL.class] || !progress ||
       progress.cancelled || !AresAudioKindLimit(kind)){Fail(error,1,@"Аудиофайл недоступен или операция отменена.");return nil;}
    BOOL scoped=[source startAccessingSecurityScopedResource];
    AresAudioExportFile *result=[self stageScoped:source trackName:trackName temporaryRoot:root
        kind:kind progress:progress didCopy:didCopy error:error];
    if(scoped)[source stopAccessingSecurityScopedResource];return result;
}
+ (instancetype)stageScoped:(NSURL *)source trackName:(NSString *)trackName temporaryRoot:(NSURL *)root
    kind:(AresAudioKind)kind progress:(NSProgress *)progress didCopy:(void (^)(uint64_t,uint64_t))didCopy error:(NSError **)error{
    unsigned long long limit=AresAudioKindLimit(kind),size=0;
    if(progress.cancelled || !ValidFile(source,kind,limit,&size)){Fail(error,1,@"Аудиофайл недоступен, повреждён или слишком велик.");return nil;}
    NSNumber *directory=nil,*link=nil;
    if(!root.isFileURL || ![root getResourceValue:&directory forKey:NSURLIsDirectoryKey error:nil] || !directory.boolValue ||
       ![root getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue){
        Fail(error,2,@"Временная папка недоступна.");return nil;
    }
    NSString *ext=source.pathExtension.lowercaseString;
    if(!ext.length || ext.length>12 || [ext rangeOfCharacterFromSet:NSCharacterSet.alphanumericCharacterSet.invertedSet].location!=NSNotFound){
        Fail(error,1,@"Неподдерживаемое расширение аудио.");return nil;
    }
    const char *path=source.fileSystemRepresentation;
    int fd=path?open(path,O_RDONLY|O_NOFOLLOW|O_NONBLOCK):-1;
    if(fd<0){Fail(error,1,@"Не удалось открыть аудиофайл.");return nil;}
    struct stat st;
    BOOL valid=fstat(fd,&st)==0 && S_ISREG(st.st_mode) && st.st_size>0 &&
        (uint64_t)st.st_size==size && size<=limit;
    if(!valid || progress.cancelled){close(fd);Fail(error,1,@"Исходный аудиофайл изменился.");return nil;}
    NSNumber *capacity=nil;
    if([root getResourceValue:&capacity forKey:NSURLVolumeAvailableCapacityKey error:nil] && capacity &&
       !AresTransferCapacityEnough(capacity.unsignedLongLongValue,0,st.st_size,limit,1,32ULL*1024*1024)){
        close(fd);Fail(error,6,@"Недостаточно свободного места для временной копии.");return nil;
    }
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *dir=[root URLByAppendingPathComponent:[@"AresVK-export-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
    if(![fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:error]){
        close(fd);return nil;
    }
    NSString *stem=trackName.length?trackName:source.lastPathComponent.stringByDeletingPathExtension;
    NSURL *dest=[dir URLByAppendingPathComponent:[SafeStem(stem) stringByAppendingPathExtension:ext] isDirectory:NO];
    BOOL ok=AresCopyBounded(fd,dest,&st,progress,didCopy);
    close(fd);unsigned long long copied=0;
    if(!ok || progress.cancelled || !ValidFile(dest,kind,limit,&copied) || copied!=size)
        ok=Fail(error,3,@"Аудиофайл не скопирован полностью или операция отменена.");
    if(ok && VoiceOgg(kind,ext)){
        // Original file export, not playback. Require a complete ordinary
        // single-stream Ogg Opus container even if Apple has no Ogg decoder.
        if(!ValidOgg(dest))ok=Fail(error,4,@"Повреждённый или неподдерживаемый Ogg/Opus.");
    }else if(ok){
        AVAudioPlayer *probe=[[AVAudioPlayer alloc] initWithContentsOfURL:dest error:nil];
        if(!probe || !isfinite(probe.duration) || probe.duration<=0)ok=Fail(error,4,@"Не удалось открыть готовый аудиофайл.");
    }
    if(!ok || progress.cancelled){[fm removeItemAtURL:dir error:nil];return nil;}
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
