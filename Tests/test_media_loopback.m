#import <Foundation/Foundation.h>
#import "AresMediaTransport.h"
#import "AresMediaHTTPPolicy.h"
#import "AresMediaRetryPolicy.h"
#import "AresPhotoFilePolicy.h"
#include <assert.h>

@interface FixtureDownload:NSObject<NSURLSessionDownloadDelegate>
@property(nonatomic,strong) dispatch_semaphore_t done;
@property(nonatomic,strong) NSData *bytes;
@property(nonatomic,strong) NSHTTPURLResponse *response;
@property(nonatomic,strong) NSError *error;
@property(nonatomic) BOOL redirected,cancelOnProgress,cancelledByFixture,oversize;
@property(nonatomic) NSUInteger callbacks;
@end
@implementation FixtureDownload
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
 willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest *))completionHandler{
    self.redirected=YES;completionHandler(nil);
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task
 didWriteData:(int64_t)delta totalBytesWritten:(int64_t)total totalBytesExpectedToWrite:(int64_t)expected{
    self.callbacks++;
    if(total>1024*1024 || expected>1024*1024){self.oversize=YES;[task cancel];return;}
    if(self.cancelOnProgress && total>0){self.cancelledByFixture=YES;[task cancel];}
}
- (void)URLSession:(NSURLSession *)session downloadTask:(NSURLSessionDownloadTask *)task didFinishDownloadingToURL:(NSURL *)location{
    NSNumber *size=nil;
    if([location getResourceValue:&size forKey:NSURLFileSizeKey error:nil] && size.unsignedLongLongValue<=1024*1024)
        self.bytes=[NSData dataWithContentsOfURL:location];
    else self.oversize=YES;
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    self.error=error;
    if([task.response isKindOfClass:NSHTTPURLResponse.class])self.response=(NSHTTPURLResponse *)task.response;
    dispatch_semaphore_signal(self.done);
}
@end
static FixtureDownload *Run(NSString *base,NSString *path,BOOL cancel){
    NSURL *url=[NSURL URLWithString:[base stringByAppendingString:path]];
    // HTTP is deliberately confined to this separately compiled test executable.
    assert([url.scheme isEqual:@"http"] && [url.host isEqual:@"127.0.0.1"]);
    assert(!AresMediaGETRequest(url)); // Production builder must reject HTTP.
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod=@"GET";request.HTTPShouldHandleCookies=NO;
    [request setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
    NSURLSessionConfiguration *cfg=AresMediaSessionConfiguration(12);
    cfg.timeoutIntervalForRequest=5; // Test deadline only, not production.
    cfg.connectionProxyDictionary=@{};
    FixtureDownload *d=[FixtureDownload new];d.done=dispatch_semaphore_create(0);d.cancelOnProgress=cancel;
    NSOperationQueue *queue=[NSOperationQueue new];queue.maxConcurrentOperationCount=1;
    NSURLSession *session=[NSURLSession sessionWithConfiguration:cfg delegate:d delegateQueue:queue];
    [[session downloadTaskWithRequest:request] resume];
    if(dispatch_semaphore_wait(d.done,dispatch_time(DISPATCH_TIME_NOW,15*NSEC_PER_SEC))!=0){
        [session invalidateAndCancel];fprintf(stderr,"Timeout: %s\n",path.UTF8String);abort();
    }
    [session finishTasksAndInvalidate];
    return d;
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
    assert(argc==2);
    NSString *base=[NSString stringWithUTF8String:argv[1]];
    NSURLComponents *parts=[NSURLComponents componentsWithString:base];
    assert([parts.scheme isEqual:@"http"] && [parts.host isEqual:@"127.0.0.1"] &&
        parts.port.integerValue>0 && parts.port.integerValue<=65535 && !parts.user && !parts.password &&
        !parts.path.length && !parts.query && !parts.fragment);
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
    assert([fm contentsOfDirectoryAtURL:root includingPropertiesForKeys:nil options:0 error:nil].count==0);
    assert([fm removeItemAtURL:root error:nil]);
    puts("PASS: real loopback NSURLSession downloads, valid/corrupt PNG, HTTP 206/403, redirect, encoding, truncated transfer, slow cancellation and cleanup");
    return 0;
}}
