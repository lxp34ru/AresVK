#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
#define ARES_RELEASE_JSON_LIMIT (128u*1024u)
NSString * _Nullable AresNewerReleaseTag(NSData *data);
NSURL * _Nullable AresReleasePage(NSString *tag);
NSURL *AresReleaseEndpoint(void);
BOOL AresReleaseResponseAllowed(NSURLResponse *response);
NS_ASSUME_NONNULL_END
