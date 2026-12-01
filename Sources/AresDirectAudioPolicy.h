#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Direct, unprotected HTTPS audio only. No stream extraction or authentication changes.
NSURL * _Nullable AresDirectAudioURL(id _Nullable value);
BOOL AresDirectAudioResponse(NSHTTPURLResponse * _Nullable response);
unsigned long long AresDirectAudioLimit(void);
NS_ASSUME_NONNULL_END
