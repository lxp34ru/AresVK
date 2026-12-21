#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Shared source and file policy for native video export. Device export requires
// explicit permission from the current model.
BOOL AresVideoExportEligible(BOOL verifiedContext,BOOL canDownloadToDevice,BOOL restricted,BOOL protectedContent);
NSURL * _Nullable AresDirectVideoURL(id _Nullable value);
// Select an existing direct MP4 URL from the native files dictionary.
NSURL * _Nullable AresDirectVideoSourceFromFiles(id _Nullable files);
BOOL AresVideoResponseAllowed(NSHTTPURLResponse * _Nullable response,NSURL * _Nullable source);
unsigned long long AresVideoFileLimit(void);
// Completed identity-encoded transfer must match any declared byte count.
BOOL AresVideoReceivedLengthAllowed(int64_t received,int64_t declared);
// Bounded container validation of a staged regular file, not playback validation.
BOOL AresVideoFileStructureAllowed(NSURL * _Nullable url);
// Asynchronous local AVFoundation metadata probe. Completion runs on a
// background queue. Does not verify every decoded frame or grant export rights.
void AresProbeVideoFile(NSURL * _Nullable url,void (^completion)(BOOL playable));
// Optional scalar-only diagnostic result, with no URL/path or error userInfo.
// The same deadline, validation and single background completion apply.
void AresProbeVideoFileWithDiagnostics(NSURL * _Nullable url,void (^completion)(BOOL playable,NSDictionary<NSString *,id> *diagnostics));
// Shared deadline seam: starts work off main, delivers once off main,
// even when the worker or timeout cleanup is blocked. Late success is refused.
typedef void (^AresVideoProbeWork)(BOOL (^pending)(void),void (^deliver)(BOOL),void (^registerTimeoutCleanup)(dispatch_block_t cleanup));
void AresRunVideoProbeDeadline(NSTimeInterval seconds,AresVideoProbeWork work,void (^completion)(BOOL));
NS_ASSUME_NONNULL_END
