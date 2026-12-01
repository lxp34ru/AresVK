#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Own sandbox storage only; each imported audio has a separate UUID directory.
@interface AresAudioStore : NSObject
- (instancetype)initWithDirectory:(NSURL *)directory;
- (nullable NSArray<NSURL *> *)items:(NSError **)error;
- (nullable NSURL *)importAudio:(NSURL *)source error:(NSError **)error;
- (BOOL)removeAudio:(NSURL *)audio error:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
