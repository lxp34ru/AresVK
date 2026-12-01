#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Helpers for a future verified native export action. These do not grant rights
// or install an adapter. Offline-cache permission alone is insufficient.
BOOL AresVideoExportEligible(BOOL verifiedContext,BOOL canDownloadToDevice,BOOL restricted,BOOL protectedContent);
NSURL * _Nullable AresDirectVideoURL(id _Nullable value);
BOOL AresVideoResponseAllowed(NSHTTPURLResponse * _Nullable response,NSURL * _Nullable source);
unsigned long long AresVideoFileLimit(void);
// Bounded container validation of a staged regular file, not playback validation.
BOOL AresVideoFileStructureAllowed(NSURL * _Nullable url);
NS_ASSUME_NONNULL_END
