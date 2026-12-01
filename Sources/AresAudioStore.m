#import "AresAudioStore.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <AVFoundation/AVFoundation.h>
#include <math.h>

static NSString *const Domain=@"AresVK.AudioStore";
static const unsigned long long MaxFile=256ULL*1024*1024,MaxTotal=1024ULL*1024*1024;
static const NSUInteger MaxItems=200;
static BOOL Fail(NSError **error,NSInteger code,NSString *message){
    if(error)*error=[NSError errorWithDomain:Domain code:code userInfo:@{NSLocalizedDescriptionKey:message}];
    return NO;
}
static BOOL SafeName(NSString *name){
    return name.length>0 && name.length<=240 && ![name hasPrefix:@"."] &&
      [name rangeOfString:@"/"].location==NSNotFound && [name rangeOfString:@"\\"].location==NSNotFound &&
      [name rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location==NSNotFound;
}
static BOOL Directory(NSURL *url){
    NSNumber *dir=nil,*link=nil;
    return url.isFileURL && [url getResourceValue:&dir forKey:NSURLIsDirectoryKey error:nil] && dir.boolValue &&
      [url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] && !link.boolValue;
}
static BOOL AudioFile(NSURL *url,unsigned long long *bytes){
    NSNumber *regular=nil,*link=nil,*size=nil;
    if(!url.isFileURL || !SafeName(url.lastPathComponent) ||
       ![url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] || !regular.boolValue ||
       ![url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] || link.boolValue ||
       ![url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] ||
       size.unsignedLongLongValue==0 || size.unsignedLongLongValue>MaxFile)return NO;
    UTType *type=[UTType typeWithFilenameExtension:url.pathExtension];
    if(![type conformsToType:UTTypeAudio])return NO;
    if(bytes)*bytes=size.unsignedLongLongValue;
    return YES;
}
@interface AresAudioStore()
@property(nonatomic,strong) NSURL *directory;
- (nullable NSURL *)importSelected:(NSURL *)source error:(NSError **)error;
@end
@implementation AresAudioStore
- (instancetype)initWithDirectory:(NSURL *)directory{
    if((self=[super init]))_directory=directory.URLByStandardizingPath;
    return self;
}
- (BOOL)ensureDirectory:(NSError **)error{
    if(!self.directory.isFileURL)return Fail(error,1,@"Неверная папка AresVK.");
    NSFileManager *fm=NSFileManager.defaultManager;
    // Do not follow a symlink already present at the storage root.
    if([fm fileExistsAtPath:self.directory.path] && !Directory(self.directory))
        return Fail(error,1,@"Папка AresVK недоступна.");
    if(![fm createDirectoryAtURL:self.directory withIntermediateDirectories:YES attributes:nil error:error])return NO;
    if(!Directory(self.directory))return Fail(error,1,@"Папка AresVK недоступна.");
    return YES;
}
- (NSArray<NSURL *> *)items:(NSError **)error{
    @synchronized(self){
        if(![self ensureDirectory:error])return nil;
        NSFileManager *fm=NSFileManager.defaultManager;
        NSArray<NSURL *> *dirs=[fm contentsOfDirectoryAtURL:self.directory includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsHiddenFiles error:error];
        if(!dirs)return nil;
        NSMutableArray<NSURL *> *out=[NSMutableArray array];
        for(NSURL *dir in dirs){
            if(![[NSUUID alloc] initWithUUIDString:dir.lastPathComponent] || !Directory(dir))continue;
            NSArray<NSURL *> *files=[fm contentsOfDirectoryAtURL:dir includingPropertiesForKeys:nil options:0 error:nil];
            if(files.count==1 && AudioFile(files.firstObject,NULL))[out addObject:files.firstObject.URLByStandardizingPath];
        }
        [out sortUsingComparator:^NSComparisonResult(NSURL *a,NSURL *b){
            NSComparisonResult r=[a.lastPathComponent localizedStandardCompare:b.lastPathComponent];
            return r==NSOrderedSame?[a.path compare:b.path]:r;
        }];
        return [out copy];
    }
}
- (NSURL *)importAudio:(NSURL *)source error:(NSError **)error{
    @synchronized(self){
        BOOL scoped=[source startAccessingSecurityScopedResource];
        NSURL *result=[self importSelected:source error:error];
        if(scoped)[source stopAccessingSecurityScopedResource];
        return result;
    }
}
- (NSURL *)importSelected:(NSURL *)source error:(NSError **)error{
    unsigned long long bytes=0;
    if(!AudioFile(source,&bytes)){Fail(error,2,@"Выберите обычный аудиофайл размером до 256 МБ.");return nil;}
    NSArray<NSURL *> *items=[self items:error];if(!items)return nil;
    unsigned long long total=0;
    for(NSURL *url in items){unsigned long long n=0;if(AudioFile(url,&n))total+=n;}
    if(items.count>=MaxItems || total>MaxTotal || bytes>MaxTotal-total){Fail(error,3,@"Достигнут лимит медиатеки: 200 файлов или 1 ГБ.");return nil;}
    NSFileManager *fm=NSFileManager.defaultManager;
    NSString *uuid=NSUUID.UUID.UUIDString;
    NSURL *stage=[self.directory URLByAppendingPathComponent:[@".import-" stringByAppendingString:uuid] isDirectory:YES];
    NSURL *dest=[self.directory URLByAppendingPathComponent:uuid isDirectory:YES];
    NSURL *copy=[stage URLByAppendingPathComponent:source.lastPathComponent isDirectory:NO];
    if(![fm createDirectoryAtURL:stage withIntermediateDirectories:NO attributes:nil error:error])return nil;
    BOOL ok=[fm copyItemAtURL:source toURL:copy error:error];
    unsigned long long copied=0;
    if(ok && (!AudioFile(copy,&copied) || copied!=bytes))ok=Fail(error,2,@"Файл изменился или скопирован не полностью.");
    if(ok){
        AVAudioPlayer *probe=[[AVAudioPlayer alloc] initWithContentsOfURL:copy error:nil];
        if(!probe || !isfinite(probe.duration) || probe.duration<=0)ok=Fail(error,4,@"Этот аудиофайл не поддерживается или повреждён.");
    }
    if(ok)ok=[fm moveItemAtURL:stage toURL:dest error:error];
    if(!ok){[fm removeItemAtURL:stage error:nil];return nil;}
    return [dest URLByAppendingPathComponent:source.lastPathComponent isDirectory:NO].URLByStandardizingPath;
}
- (BOOL)removeAudio:(NSURL *)audio error:(NSError **)error{
    @synchronized(self){
        NSArray<NSURL *> *items=[self items:error];if(!items)return NO;
        NSURL *matched=nil;
        for(NSURL *url in items)if([url.path isEqualToString:audio.URLByStandardizingPath.path]){matched=url;break;}
        if(!matched)return Fail(error,5,@"Файл не принадлежит медиатеке AresVK.");
        // Only the matched, validated audio is deleted. Never recursively delete an arbitrary path.
        NSFileManager *fm=NSFileManager.defaultManager;
        if(![fm removeItemAtURL:matched error:error])return NO;
        NSURL *parent=[matched URLByDeletingLastPathComponent];
        NSArray *remaining=[fm contentsOfDirectoryAtURL:parent includingPropertiesForKeys:nil options:0 error:nil];
        if(remaining && remaining.count==0)[fm removeItemAtURL:parent error:nil];
        return YES;
    }
}
@end
