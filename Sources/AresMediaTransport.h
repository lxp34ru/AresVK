#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Configuration is shared by the production media sessions and the
// account-free transport test. A production request still requires HTTPS.
NSURLSessionConfiguration *AresMediaSessionConfiguration(NSTimeInterval resourceTimeout);
NSMutableURLRequest * _Nullable AresMediaGETRequest(NSURL *source);
NS_ASSUME_NONNULL_END
