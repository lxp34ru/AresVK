#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Transient copy of a completed, authorized audio file. No downloader or persistent library.
@interface AresAudioExportFile : NSObject
@property(nonatomic,readonly) NSURL *fileURL;
+ (nullable instancetype)stageAudioAtURL:(NSURL *)source
                              trackName:(nullable NSString *)trackName
                          temporaryRoot:(NSURL *)root
                                  error:(NSError **)error;
- (void)discard;
@end
NS_ASSUME_NONNULL_END
