#import "AresMediaTransport.h"
#import "AresProfilePolicy.h"
NSURLSessionConfiguration *AresMediaSessionConfiguration(NSTimeInterval resourceTimeout){
    NSURLSessionConfiguration *cfg=NSURLSessionConfiguration.ephemeralSessionConfiguration;
    cfg.HTTPCookieStorage=nil;cfg.HTTPShouldSetCookies=NO;cfg.URLCredentialStorage=nil;cfg.URLCache=nil;
    cfg.requestCachePolicy=NSURLRequestReloadIgnoringLocalCacheData;
    cfg.timeoutIntervalForRequest=30;cfg.timeoutIntervalForResource=resourceTimeout;
    cfg.HTTPAdditionalHeaders=@{};cfg.allowsCellularAccess=YES;
    return cfg;
}
NSMutableURLRequest *AresMediaGETRequest(NSURL *source){
    if(![source isKindOfClass:NSURL.class] || ![AresProfileImageURL(source) isEqual:source])return nil;
    NSMutableURLRequest *request=[NSMutableURLRequest requestWithURL:source cachePolicy:NSURLRequestReloadIgnoringLocalCacheData timeoutInterval:30];
    request.HTTPMethod=@"GET";request.HTTPShouldHandleCookies=NO;
    [request setValue:@"identity" forHTTPHeaderField:@"Accept-Encoding"];
    return request;
}
