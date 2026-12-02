#ifndef ARES_MEDIA_HTTP_POLICY_H
#define ARES_MEDIA_HTTP_POLICY_H
#import <Foundation/Foundation.h>
// Transport invariants. Caller separately verifies URL, MIME, status, rights.
static inline BOOL AresMediaIdentityResponse(NSHTTPURLResponse *response){
    if(![response isKindOfClass:NSHTTPURLResponse.class])return NO;
    NSString *encoding=[response valueForHTTPHeaderField:@"Content-Encoding"];
    return (!encoding.length || [encoding.lowercaseString isEqualToString:@"identity"]) &&
           ![response valueForHTTPHeaderField:@"Content-Range"].length;
}
static inline BOOL AresMediaLengthAllowed(int64_t received,int64_t declared,uint64_t limit){
    return limit>0 && received>0 && (uint64_t)received<=limit &&
           (declared==-1 || declared==received);
}
#endif
