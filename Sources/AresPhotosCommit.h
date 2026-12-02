#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// System Photos transaction for caller-owned, already validated local files.
// Does not request permission, fetch data, select native content or grant
// export rights. Production callers must separately verify their host and
// current native authorization. Keep files alive until completion.
typedef NS_ENUM(NSUInteger,AresPhotosKind){AresPhotosKindPhoto=0,AresPhotosKindVideo=1};
typedef void (^AresPhotosCompletion)(BOOL success,NSUInteger requested,NSError * _Nullable error);
// NO means rejected synchronously, with no request or callback. YES means
// one submitted transaction; completion runs on main exactly once.
BOOL AresCommitValidatedPhotosFiles(NSArray<NSURL *> *files,AresPhotosKind kind,AresPhotosCompletion completion);
NS_ASSUME_NONNULL_END
