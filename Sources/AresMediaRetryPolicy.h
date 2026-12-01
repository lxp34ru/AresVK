#ifndef ARES_MEDIA_RETRY_POLICY_H
#define ARES_MEDIA_RETRY_POLICY_H
#import <Foundation/Foundation.h>

// Retry only an explicit first attempt that failed before a file was accepted.
// Do not retry policy, authentication, certificate, or cancellation failures.
static inline BOOL AresMediaMayRetry(NSError * _Nullable error,unsigned attempts,
    BOOL active,BOOL policyFailure,BOOL fileAccepted){
    if(!error || attempts!=1 || !active || policyFailure || fileAccepted ||
       ![error.domain isEqualToString:NSURLErrorDomain])return NO;
    switch(error.code){
        case NSURLErrorTimedOut:
        case NSURLErrorNetworkConnectionLost:
        case NSURLErrorNotConnectedToInternet:
        case NSURLErrorCannotConnectToHost:return YES;
        default:return NO;
    }
}
#endif
