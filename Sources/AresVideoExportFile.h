#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Owns a temporary copy of a completed, authorized local video, not a download
// or a grant of native export permission. The caller must revalidate eligibility
// before presenting any export UI. Completion runs off the main queue.
@interface AresVideoExportFile:NSObject
@property(nonatomic,readonly) NSURL *fileURL;
+ (void)stageVideoAtURL:(NSURL *)source temporaryRoot:(NSURL *)root
             completion:(void (^)(AresVideoExportFile * _Nullable file))completion;
- (void)discard;
@end
NS_ASSUME_NONNULL_END
