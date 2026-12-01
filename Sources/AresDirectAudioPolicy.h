#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Direct, unprotected HTTPS audio only. No stream extraction or authentication changes.
NSURL * _Nullable AresDirectAudioURL(id _Nullable value);
BOOL AresDirectAudioResponse(NSHTTPURLResponse * _Nullable response);
BOOL AresDirectAudioResponseForSource(NSHTTPURLResponse * _Nullable response,NSURL * _Nullable source);
unsigned long long AresDirectAudioLimit(void);
// Budget includes a bounded reserve and the number of concurrent staging copies.
BOOL AresAudioCapacityEnough(unsigned long long available,unsigned long long bytes,unsigned copies);
BOOL AresAudioMayRetry(NSError * _Nullable error,unsigned attempts,BOOL active,BOOL policyFailure);
BOOL AresAudioProgressDue(double last,double now,BOOL complete);
NS_ASSUME_NONNULL_END
