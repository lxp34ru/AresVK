#import <Foundation/Foundation.h>
#import "AresMediaTransport.h"
#import "AresMediaStream.h"
#import "AresMediaHTTPPolicy.h"
#import "AresMediaRetryPolicy.h"
#import "AresPhotoFilePolicy.h"
#include <assert.h>

@interface FixtureDownload:NSObject<AresMediaStreamDelegate>
@property(nonatomic,strong) dispatch_semaphore_t done;
@property(nonatomic,strong) NSData *bytes;
@property(nonatomic,strong) NSHTTPURLResponse *response;
@property(nonatomic,strong) NSError *error;
@property(nonatomic) BOOL redirected,cancelOnProgress,cancelledByFixture,oversize;
@property(nonatomic) NSUInteger callbacks;
@property(nonatomic) int64_t maxReceived;
@end
@implementation FixtureDownload
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
 willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest *))completionHandler{
    self.redirected=YES;completionHandler(nil);
}
- (void)mediaSession:(NSURLSession *)session task:(NSURLSessionTask *)task received:(int64_t)delta total:(int64_t)total expected:(int64_t)expected{
    self.callbacks++;self.maxReceived=MAX(self.maxReceived,total);
    if(total>1024*1024 || expected>1024*1024){self.oversize=YES;[task cancel];return;}
    if(self.cancelOnProgress && total>0){self.cancelledByFixture=YES;[task cancel];}
}
- (void)mediaSession:(NSURLSession *)session task:(NSURLSessionTask *)task finishedFile:(NSURL *)location{
    NSNumber *size=nil;
    if([location getResourceValue:&size forKey:NSURLFileSizeKey error:nil] && size.unsignedLongLongValue<=1024*1024)
        self.bytes=[NSData dataWithContentsOfURL:location];
    else self.oversize=YES;
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    self.error=error;
    if(!self.response && [task.response isKindOfClass:NSHTTPURLResponse.class])self.response=(NSHTTPURLResponse *)task.response;
    dispatch_semaphore_signal(self.done);
}
@end
static FixtureDownload *RunWithTimeout(NSString *base,NSString *path,BOOL cancel,
                                       NSTimeInterval requestTimeout,NSTimeInterval resourceTimeout){
    NSURL *url=[NSURL URLWithString:[base stringByAppendingString:path]];
    // Both transports are confined to loopback in this separate test binary.
    assert(([url.scheme isEqual:@"http"] || [url.scheme isEqual:@"https"]) && [url.host isEqual:@"127.0.0.1"]);
    assert(!AresMediaGETRequest(url)); // Production rejects HTTP and the fixture's nonstandard TLS port.
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod=@"GET";request.HTTPShouldHandleCookies=NO;request.timeoutInterval=requestTimeout;
    [request setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
    NSURLSessionConfiguration *cfg=AresMediaSessionConfiguration(resourceTimeout);
    cfg.timeoutIntervalForRequest=requestTimeout;
    cfg.connectionProxyDictionary=@{};
    FixtureDownload *d=[FixtureDownload new];d.done=dispatch_semaphore_create(0);d.cancelOnProgress=cancel;
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    assert([NSFileManager.defaultManager createDirectoryAtURL:root withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]);
    dispatch_queue_t queue=dispatch_queue_create("org.aresvk.loopback.callback",DISPATCH_QUEUE_SERIAL);
    NSURLSession *session=AresMediaStreamSession(cfg,root,1024*1024,^BOOL(NSHTTPURLResponse *response){
        dispatch_sync(queue,^{d.response=response;});
        return response.statusCode==200 && [response.MIMEType isEqual:@"image/png"];
    },d,queue);
    [[session dataTaskWithRequest:request] resume];
    if(dispatch_semaphore_wait(d.done,dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC))!=0){
        [session invalidateAndCancel];fprintf(stderr,"Timeout: %s\n",path.UTF8String);abort();
    }
    // The delegate reports completion before the transport removes its private directory.
    // Wait for that bounded cleanup, then remove the fixture-owned parent.
    for(unsigned i=0;i<100;i++){
        if([NSFileManager.defaultManager contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:nil].count==0)break;
        [NSThread sleepForTimeInterval:0.02];
    }
    assert([NSFileManager.defaultManager contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:nil].count==0);
    assert([NSFileManager.defaultManager removeItemAtURL:root error:nil]);
    return d;
}
static FixtureDownload *Run(NSString *base,NSString *path,BOOL cancel){
    return RunWithTimeout(base,path,cancel,5,12);
}
static void RequireLoopbackBase(NSString *base,NSString *scheme){
    NSURLComponents *parts=[NSURLComponents componentsWithString:base];
    assert([parts.scheme isEqual:scheme] && [parts.host isEqual:@"127.0.0.1"] &&
           parts.port.integerValue>1024 && parts.port.integerValue<=65535 && !parts.user && !parts.password &&
           !parts.path.length && !parts.query && !parts.fragment);
}
static BOOL Complete(FixtureDownload *d){
    return !d.error && !d.redirected && !d.oversize && d.response.statusCode==200 &&
        AresMediaIdentityResponse(d.response) &&
        AresMediaLengthAllowed(d.bytes.length,d.response.expectedContentLength,1024*1024);
}
static BOOL Photo(FixtureDownload *d,NSURL *root){
    if(!Complete(d))return NO;
    NSURL *file=[root URLByAppendingPathComponent:@"fixture.png"];
    if(![d.bytes writeToURL:file atomically:YES])return NO;
    BOOL valid=AresPhotoFileValid(file,@"image/png");
    [NSFileManager.defaultManager removeItemAtURL:file error:nil];return valid;
}
int main(int argc,const char *argv[]){@autoreleasepool{
    assert(argc==3);
    NSString *base=[NSString stringWithUTF8String:argv[1]];
    NSString *tls=[NSString stringWithUTF8String:argv[2]];
    RequireLoopbackBase(base,@"http");RequireLoopbackBase(tls,@"https");
    NSURLSessionConfiguration *cfg=AresMediaSessionConfiguration(120);
    assert(!cfg.HTTPCookieStorage && !cfg.HTTPShouldSetCookies && !cfg.URLCredentialStorage && !cfg.URLCache);
    assert(cfg.timeoutIntervalForRequest==30 && cfg.timeoutIntervalForResource==120);
    NSURL *source=[NSURL URLWithString:@"https://example.test/track.wav?key=fixture"];
    NSMutableURLRequest *get=AresMediaGETRequest(source);
    assert(get && [get.URL isEqual:source] && [get.HTTPMethod isEqual:@"GET"] &&
           !get.HTTPShouldHandleCookies && [[get valueForHTTPHeaderField:@"Accept-Encoding"] isEqual:@"identity"]);
    for(NSString *bad in @[@"http://example.test/track.wav",@"https://u:p@example.test/track.wav",
                          @"https://example.test:444/track.wav",@"https://example.test/track.wav#fragment"])
        assert(!AresMediaGETRequest([NSURL URLWithString:bad]));
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    NSFileManager *fm=NSFileManager.defaultManager;
    assert([fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]);
    FixtureDownload *ok=Run(base,@"/ok",NO);
    assert(Photo(ok,root));
    FixtureDownload *again=Run(base,@"/ok",NO);assert(Photo(again,root));
    FixtureDownload *corrupt=Run(base,@"/corrupt",NO);assert(Complete(corrupt) && !Photo(corrupt,root));
    FixtureDownload *partial=Run(base,@"/partial",NO);assert(!Complete(partial) && partial.response.statusCode==206);
    FixtureDownload *redirect=Run(base,@"/redirect",NO);assert(redirect.redirected && !Complete(redirect));
    FixtureDownload *denied=Run(base,@"/denied",NO);assert(!Complete(denied) && denied.response.statusCode==403);
    FixtureDownload *encoded=Run(base,@"/encoded",NO);assert(!Complete(encoded));
    FixtureDownload *cut=Run(base,@"/cut",NO);assert(!Complete(cut));
    FixtureDownload *slow=Run(base,@"/slow",YES);
    assert(slow.cancelledByFixture && slow.callbacks>0 && slow.error.code==NSURLErrorCancelled && !Complete(slow));
    assert(!AresMediaMayRetry(slow.error,1,YES,NO,NO));
    FixtureDownload *large=Run(base,@"/large",NO);
    assert(!Complete(large) && !large.bytes && large.callbacks==0 && [large.error.domain isEqual:@"AresVK.MediaStream"]);
    FixtureDownload *chunked=Run(base,@"/chunked-large",NO);
    assert(!Complete(chunked) && !chunked.bytes && chunked.callbacks>0 && chunked.maxReceived<=1024*1024 &&
           [chunked.error.domain isEqual:@"AresVK.MediaStream"]);
    assert(!AresMediaMayRetry(chunked.error,1,YES,NO,NO));
    FixtureDownload *exact=Run(base,@"/exact-limit",NO);
    assert(Complete(exact) && exact.bytes.length==1024*1024 && exact.maxReceived==1024*1024);
    FixtureDownload *unknown=Run(base,@"/chunked-ok",NO);
    assert(Photo(unknown,root) && [unknown.bytes isEqual:ok.bytes]);
    FixtureDownload *timedOut=RunWithTimeout(base,@"/delay",NO,1,3);
    assert([timedOut.error.domain isEqual:NSURLErrorDomain] && timedOut.error.code==NSURLErrorTimedOut);
    assert(!timedOut.bytes && AresMediaMayRetry(timedOut.error,1,YES,NO,NO));
    assert(!AresMediaMayRetry(timedOut.error,2,YES,NO,NO));
    FixtureDownload *retried=RunWithTimeout(base,@"/delay",NO,7,10);
    assert(Photo(retried,root) && [retried.bytes isEqual:ok.bytes]);
    dispatch_apply(2,dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^(size_t index){
        @autoreleasepool{
            FixtureDownload *d=Run(base,@"/concurrent-ok",NO);
            assert(Complete(d) && [d.bytes isEqual:ok.bytes]);
        }
    });
    FixtureDownload *untrusted=Run(tls,@"/untrusted-tls",NO);
    assert(!untrusted.bytes && !untrusted.response && untrusted.callbacks==0);
    assert([untrusted.error.domain isEqual:NSURLErrorDomain] &&
           (untrusted.error.code==NSURLErrorServerCertificateUntrusted ||
            untrusted.error.code==NSURLErrorServerCertificateHasUnknownRoot ||
            untrusted.error.code==NSURLErrorSecureConnectionFailed));
    assert(!AresMediaMayRetry(untrusted.error,1,YES,NO,NO));
    assert([fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:nil].count==0);
    assert([fm removeItemAtURL:root error:nil]);
    puts("PASS: real loopback NSURLSession downloads, valid/corrupt PNG, HTTP 206/403, redirect, encoding, truncated transfer, slow cancellation, strict declared and chunked byte limits and cleanup");
    puts("PASS: real timeout and bounded retry policy, concurrent independent streams, untrusted TLS rejected by default trust");
    return 0;
}}
