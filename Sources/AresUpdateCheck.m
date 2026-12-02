#import <UIKit/UIKit.h>
#import "AresUpdateCheck.h"
#import "AresReleasePolicy.h"
#import "AresRuntime.h"
#import "AresHostProbe.h"
#import "AresMediaTransport.h"
#import <CoreFoundation/CoreFoundation.h>

static NSString *const OptInKey=@"AresVK.NotifyUpdates.v1";
static BOOL attempted;
@interface AresReleaseRequest:NSObject<NSURLSessionDataDelegate>
@property(nonatomic,strong) NSURLSession *session;
@property(nonatomic,strong) NSMutableData *body;
@property(nonatomic) BOOL accepted;
@end
static AresReleaseRequest *active;
AresStatus AresUpdateStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    return AresVerifiedHost()?ARES_READY:ARES_HOST_CHANGED;
}
BOOL AresUpdateEnabled(void){
    if(AresUpdateStatus()!=ARES_READY)return NO;
    id value=[NSUserDefaults.standardUserDefaults objectForKey:OptInKey];
    return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID() && [value boolValue];
}
static BOOL Foreground(void){return UIApplication.sharedApplication.applicationState==UIApplicationStateActive;}
static void Offer(NSString *tag){
    if(!tag || !AresUpdateEnabled() || !Foreground())return;
    UIViewController *p=AresVisiblePresenter();NSURL *page=AresReleasePage(tag);
    if(!page || !p.viewIfLoaded.window || p.presentedViewController || p.isBeingDismissed ||
       p.transitionCoordinator || p.viewIfLoaded.window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       [p isKindOfClass:UIAlertController.class])return;
    UIAlertController *alert=[UIAlertController alertControllerWithTitle:@"Обновление AresVK"
        message:[NSString stringWithFormat:@"Доступен релиз %@. Установка автоматически не выполняется.",tag]
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Позже" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Открыть GitHub" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        if(AresUpdateEnabled() && Foreground())[UIApplication.sharedApplication openURL:page options:@{} completionHandler:nil];
    }]];
    [p presentViewController:alert animated:YES completion:nil];
}
@implementation AresReleaseRequest
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task
 willPerformHTTPRedirection:(NSHTTPURLResponse *)response newRequest:(NSURLRequest *)request
 completionHandler:(void (^)(NSURLRequest *))completionHandler{completionHandler(nil);}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task
 didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler{
    self.accepted=self==active && AresUpdateEnabled() && Foreground() && AresReleaseResponseAllowed(response);
    completionHandler(self.accepted?NSURLSessionResponseAllow:NSURLSessionResponseCancel);
}
- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data{
    if(self!=active || !self.accepted || !AresUpdateEnabled() || !Foreground() ||
       data.length>ARES_RELEASE_JSON_LIMIT-self.body.length){
        self.accepted=NO;[task cancel];return;
    }
    [self.body appendData:data];
}
- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error{
    BOOL current=self==active;
    if(current)active=nil;
    [session finishTasksAndInvalidate];self.session=nil;
    if(!current || error || !self.accepted || !AresUpdateEnabled() || !Foreground())return;
    Offer(AresNewerReleaseTag(self.body));
}
@end
void AresRunUpdateCheckIfReady(void){
    if(!AresUpdateEnabled() || !Foreground() || attempted || active)return;
    UIViewController *p=AresVisiblePresenter();
    if(!p.viewIfLoaded.window || p.viewIfLoaded.window.windowScene.activationState!=UISceneActivationStateForegroundActive)return;
    NSMutableURLRequest *request=AresMediaGETRequest(AresReleaseEndpoint());
    if(!request)return;
    [request setValue:@"application/vnd.github+json" forHTTPHeaderField:@"Accept"];
    [request setValue:@"AresVK" forHTTPHeaderField:@"User-Agent"];
    request.timeoutInterval=15;
    NSURLSessionConfiguration *cfg=AresMediaSessionConfiguration(20);
    cfg.timeoutIntervalForRequest=15;
    AresReleaseRequest *check=[AresReleaseRequest new];check.body=[NSMutableData data];
    check.session=[NSURLSession sessionWithConfiguration:cfg delegate:check delegateQueue:NSOperationQueue.mainQueue];
    attempted=YES;active=check;
    [[check.session dataTaskWithRequest:request] resume];
}
AresState AresRequestUpdateCheck(BOOL enabled){
    AresStatus status=AresUpdateStatus();
    if(status!=ARES_READY)return AresRequest(status,false);
    BOOL wasEnabled=AresUpdateEnabled();
    [NSUserDefaults.standardUserDefaults setBool:enabled forKey:OptInKey];
    if(!enabled){
        AresReleaseRequest *check=active;active=nil;
        [check.session invalidateAndCancel];check.session=nil;attempted=NO;
    }else{
        if(!wasEnabled)attempted=NO;
        AresRunUpdateCheckIfReady();
    }
    return AresRequest(status,enabled);
}
