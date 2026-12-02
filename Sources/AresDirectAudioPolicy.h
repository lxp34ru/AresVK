#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSUInteger,AresAudioKind){
    AresAudioKindMusic=0,AresAudioKindVoice=1,AresAudioKindClip=2
};
// A verified current native context and explicit right to export this exact
// audio are required, not just playback availability.
BOOL AresAudioExportEligible(AresAudioKind kind,BOOL verifiedContext,BOOL canExport,BOOL restricted,BOOL protectedContent);
unsigned long long AresAudioKindLimit(AresAudioKind kind);
BOOL AresAudioReceivedLengthAllowed(AresAudioKind kind,int64_t received,int64_t declared);
BOOL AresAudioResponseForKind(NSHTTPURLResponse * _Nullable response,NSURL * _Nullable source,AresAudioKind kind);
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
