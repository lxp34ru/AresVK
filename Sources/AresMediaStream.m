#import "AresMediaStream.h"
#import "AresMediaHTTPPolicy.h"
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <sys/stat.h>
static NSError *StreamError(NSString *reason){
    // Policy and local storage errors must not be retried as network failures.
    return [NSError errorWithDomain:@"AresVK.MediaStream" code:1 userInfo:@{NSLocalizedDescriptionKey:reason}];
}
@interface AresMediaStream:NSObject<NSURLSessionDataDelegate>
@property(nonatomic,strong) NSURL *root,*directory,*file;
@property(nonatomic,strong) id<AresMediaStreamDelegate> client;
@property(nonatomic,strong) dispatch_queue_t callbackQueue;
@property(nonatomic,copy) AresMediaStreamResponsePolicy policy;
@property(nonatomic,strong) NSError *failure;
@property(nonatomic) uint64_t limit,received;
@property(nonatomic) int64_t expected;
@property(nonatomic) int descriptor;
@property(nonatomic) BOOL accepted,completed;
@end
@implementation AresMediaStream
- (instancetype)init{if((self=[super init]))_descriptor=-1;return self;}
- (void)clean{
    if(self.descriptor>=0){close(self.descriptor);self.descriptor=-1;}
    if(self.directory)[NSFileManager.defaultManager removeItemAtURL:self.directory error:nil];
    self.directory=nil;self.file=nil;
}
- (void)dealloc{if(_descriptor>=0)close(_descriptor);if(_directory)[NSFileManager.defaultManager removeItemAtURL:_directory error:nil];}
- (void)fail:(NSString *)reason task:(NSURLSessionTask *)task{
    if(!self.failure)self.failure=StreamError(reason);
    [task cancel];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
 willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest *))completionHandler{
    self.failure=StreamError(@"Перенаправление не поддерживается.");
    if([self.client respondsToSelector:@selector(URLSession:task:willPerformHTTPRedirection:newRequest:completionHandler:)])
        dispatch_sync(self.callbackQueue,^{[self.client URLSession:session task:task willPerformHTTPRedirection:response newRequest:request completionHandler:^(NSURLRequest *ignored){}];});
    completionHandler(nil);
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
 didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge
 completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition,NSURLCredential *))completionHandler{
    if([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust])
        completionHandler(NSURLSessionAuthChallengePerformDefaultHandling,nil);
    else completionHandler(NSURLSessionAuthChallengeCancelAuthenticationChallenge,nil);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveResponse:(NSURLResponse *)response
 completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler{
    int64_t length=response.expectedContentLength;
    if(self.completed || self.accepted || self.failure || task.state==NSURLSessionTaskStateCanceling ||
       ![response isKindOfClass:NSHTTPURLResponse.class] || ![response.URL isEqual:task.originalRequest.URL] ||
       !AresMediaIdentityResponse((id)response) || !self.policy((id)response) ||
       (length!=-1 && (length<=0 || (uint64_t)length>self.limit))){
        self.failure=StreamError(@"Ответ или размер файла не поддерживается.");completionHandler(NSURLSessionResponseCancel);return;
    }
    NSURL *directory=[self.root URLByAppendingPathComponent:[@"AresVK-stream-" stringByAppendingString:NSUUID.UUID.UUIDString] isDirectory:YES];
    if(![NSFileManager.defaultManager createDirectoryAtURL:directory withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){
        self.failure=StreamError(@"Не удалось создать временную папку.");completionHandler(NSURLSessionResponseCancel);return;
    }
    self.directory=directory;self.file=[directory URLByAppendingPathComponent:@"body"];
    self.descriptor=open(self.file.fileSystemRepresentation,O_WRONLY|O_CREAT|O_EXCL|O_NOFOLLOW,0600);
    if(self.descriptor<0){self.failure=StreamError(@"Не удалось открыть временный файл.");completionHandler(NSURLSessionResponseCancel);return;}
    self.expected=length;self.accepted=YES;completionHandler(NSURLSessionResponseAllow);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data{
    if(self.completed || self.failure || task.state==NSURLSessionTaskStateCanceling)return;
    uint64_t length=data.length;
    if(!self.accepted || self.descriptor<0 || self.received>self.limit || length>self.limit-self.received ||
       (self.expected>=0 && (self.received>(uint64_t)self.expected || length>(uint64_t)self.expected-self.received))){
        [self fail:@"Превышен допустимый размер файла." task:task];return;
    }
    if(!length)return;
    // Reject the whole overflowing callback before writing any of it.
    const unsigned char *bytes=data.bytes;size_t offset=0;
    while(offset<data.length){
        if(task.state==NSURLSessionTaskStateCanceling)return;
        size_t count=MIN((NSUInteger)65536,data.length-offset);
        ssize_t n=write(self.descriptor,bytes+offset,count);
        if(n<0 && errno==EINTR)continue;
        if(n<=0 || (size_t)n>count){[self fail:@"Ошибка записи временного файла." task:task];return;}
        offset+=(size_t)n;
    }
    self.received+=length;
    int64_t total=(int64_t)self.received,expected=self.expected;
    dispatch_sync(self.callbackQueue,^{[self.client mediaSession:session task:task received:(int64_t)length total:total expected:expected];});
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    if(self.completed)return;self.completed=YES;
    NSError *result=self.failure?:error;
    if(self.descriptor>=0){
        struct stat st;
        BOOL exact=fstat(self.descriptor,&st)==0 && S_ISREG(st.st_mode) && st.st_size>=0 && (uint64_t)st.st_size==self.received;
        int rc=close(self.descriptor);self.descriptor=-1;
        if(!result && (!exact || rc!=0))result=StreamError(@"Временный файл повреждён.");
    }
    if(!result && (!self.accepted || !self.file || !AresMediaLengthAllowed((int64_t)self.received,self.expected,self.limit)))
        result=StreamError(@"Файл загружен не полностью.");
    id<AresMediaStreamDelegate> client=self.client;
    dispatch_sync(self.callbackQueue,^{
        if(!result)[client mediaSession:session task:task finishedFile:self.file];
        [client URLSession:session task:task didCompleteWithError:result];
    });
    [self clean];self.client=nil;self.policy=nil;
    [session finishTasksAndInvalidate];
}
@end
NSURLSession *AresMediaStreamSession(NSURLSessionConfiguration *configuration,NSURL *root,uint64_t limit,
    AresMediaStreamResponsePolicy policy,id<AresMediaStreamDelegate> delegate,dispatch_queue_t callbackQueue){
    NSCParameterAssert(configuration && root.isFileURL && limit>0 && limit<=INT64_MAX && policy && delegate && callbackQueue);
    AresMediaStream *stream=[AresMediaStream new];stream.root=root;stream.limit=limit;
    stream.policy=policy;stream.client=delegate;stream.callbackQueue=callbackQueue;
    NSOperationQueue *queue=[NSOperationQueue new];queue.maxConcurrentOperationCount=1;
    queue.qualityOfService=NSQualityOfServiceUtility;
    return [NSURLSession sessionWithConfiguration:configuration delegate:stream delegateQueue:queue];
}
