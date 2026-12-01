#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Owns a temporary copy of a completed, authorized local video, not a download
// or a grant of native export permission. The caller must revalidate eligibility
// before presenting any export UI. Completion runs off the main queue.
@interface AresVideoExportFile:NSObject
@property(nonatomic,readonly) NSURL *fileURL;
+ (void)stageVideoAtURL:(NSURL *)source temporaryRoot:(NSURL *)root
             completion:(void (^)(AresVideoExportFile * _Nullable file))completion;
// The supplied progress is cancellable from any queue. didCopy runs on the
// worker queue after each bounded chunk. A cancelled operation returns nil;
// cancellation during the metadata probe is observed before delivering a file.
+ (void)stageVideoAtURL:(NSURL *)source temporaryRoot:(NSURL *)root
              progress:(NSProgress *)progress
               didCopy:(void (^ _Nullable)(uint64_t copied,uint64_t total))didCopy
            completion:(void (^)(AresVideoExportFile * _Nullable file))completion;
- (void)discard;
@end
NS_ASSUME_NONNULL_END
