#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// A single-task data session, with serialized disk writes on a private queue.
// Delegate callbacks are synchronous on the supplied separate callback queue.
// The completed file is valid only during mediaSession:task:finishedFile:.
// Callers must move or copy it there. No partial file is ever delivered.
@protocol AresMediaStreamDelegate <NSURLSessionTaskDelegate>
- (void)mediaSession:(NSURLSession *)session task:(NSURLSessionTask *)task received:(int64_t)delta total:(int64_t)total expected:(int64_t)expected;
- (void)mediaSession:(NSURLSession *)session task:(NSURLSessionTask *)task finishedFile:(NSURL *)location;
@end
typedef BOOL (^AresMediaStreamResponsePolicy)(NSHTTPURLResponse *response);
NSURLSession *AresMediaStreamSession(NSURLSessionConfiguration *configuration,NSURL *temporaryRoot,uint64_t limit,
    AresMediaStreamResponsePolicy policy,id<AresMediaStreamDelegate> delegate,dispatch_queue_t callbackQueue);
NS_ASSUME_NONNULL_END
