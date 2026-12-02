#import <Foundation/Foundation.h>
#import "AresDirectAudioPolicy.h"
NS_ASSUME_NONNULL_BEGIN
// Transient copy of a completed, authorized audio file. No downloader or persistent library.
@interface AresAudioExportFile : NSObject
@property(nonatomic,readonly) NSURL *fileURL;
+ (nullable instancetype)stageAudioAtURL:(NSURL *)source
                              trackName:(nullable NSString *)trackName
                          temporaryRoot:(NSURL *)root
                                  error:(NSError **)error;
// Synchronous worker API; never run large copies on the UI thread.
+ (nullable instancetype)stageAudioAtURL:(NSURL *)source trackName:(nullable NSString *)trackName
    temporaryRoot:(NSURL *)root kind:(AresAudioKind)kind progress:(NSProgress *)progress
    didCopy:(void (^ _Nullable)(uint64_t copied,uint64_t total))didCopy error:(NSError **)error;
- (void)discard;
@end
NS_ASSUME_NONNULL_END
