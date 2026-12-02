#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Never mutates the source, never returns an empty page in place of a
// nonempty page, and rejects mixed wrapper classes. Host ownership and
// generation checks remain the caller's responsibility.
NSArray *AresProjectFeedPage(NSArray *source,Class exactWrapper,uint32_t enabledMask,uint32_t (^classify)(id item));
NS_ASSUME_NONNULL_END
