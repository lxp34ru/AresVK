#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Helpers for a future verified native export action. These do not grant rights
// or install an adapter. Offline-cache permission alone is insufficient.
BOOL AresVideoExportEligible(BOOL verifiedContext,BOOL canDownloadToDevice,BOOL restricted,BOOL protectedContent);
NSURL * _Nullable AresDirectVideoURL(id _Nullable value);
BOOL AresVideoResponseAllowed(NSHTTPURLResponse * _Nullable response,NSURL * _Nullable source);
unsigned long long AresVideoFileLimit(void);
// Completed identity-encoded transfer must match any declared byte count.
BOOL AresVideoReceivedLengthAllowed(int64_t received,int64_t declared);
// Bounded container validation of a staged regular file, not playback validation.
BOOL AresVideoFileStructureAllowed(NSURL * _Nullable url);
// Asynchronous local AVFoundation metadata probe. Completion runs on a
// background queue. Does not verify every decoded frame or grant export rights.
void AresProbeVideoFile(NSURL * _Nullable url,void (^completion)(BOOL playable));
// Shared deadline seam: starts work off main, delivers once off main,
// even when the worker or timeout cleanup is blocked. Late success is refused.
typedef void (^AresVideoProbeWork)(BOOL (^pending)(void),void (^deliver)(BOOL),void (^registerTimeoutCleanup)(dispatch_block_t cleanup));
void AresRunVideoProbeDeadline(NSTimeInterval seconds,AresVideoProbeWork work,void (^completion)(BOOL));
NS_ASSUME_NONNULL_END
