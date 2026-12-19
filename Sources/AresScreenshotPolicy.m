#import "AresScreenshotPolicy.h"
#import <CoreFoundation/CoreFoundation.h>
#include <limits.h>
#include <string.h>

static NSNumber *Integer(id value){
    if([value isKindOfClass:NSNumber.class]){
        if(CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID() ||
           [value isKindOfClass:NSDecimalNumber.class])return nil;
        const char *type=[value objCType];
        if(!type || !*type || type[1] || !strchr("cCsSiIlLqQ",*type))return nil;
        if(strchr("CSILQ",*type) && [value unsignedLongLongValue]>LLONG_MAX)return nil;
        return @([value longLongValue]);
    }
    if(![value isKindOfClass:NSString.class])return nil;
    NSString *text=value;NSUInteger length=text.length;
    if(!length || length>20)return nil;
    unichar chars[20];[text getCharacters:chars range:NSMakeRange(0,length)];
    BOOL negative=chars[0]=='-';NSUInteger start=negative?1:0;
    if(start==length || (chars[start]=='0' && (negative || length-start>1)))return nil;
    uint64_t limit=(uint64_t)LLONG_MAX+(negative?1:0),number=0;
    for(NSUInteger i=start;i<length;i++){
        if(chars[i]<'0' || chars[i]>'9')return nil;
        unsigned digit=chars[i]-'0';
        if(number>(limit-digit)/10)return nil;
        number=number*10+digit;
    }
    if(negative && number==(uint64_t)LLONG_MAX+1)return @(LLONG_MIN);
    return @(negative?-(long long)number:(long long)number);
}
NSDictionary *AresScreenshotIdentity(id method,id parameters){
    if(![method isKindOfClass:NSString.class] || ![method isEqualToString:@"messages.sendService"] ||
       ![parameters isKindOfClass:NSDictionary.class] || [parameters count]!=3)return nil;
    id action=parameters[@"action_type"];
    if(![action isKindOfClass:NSString.class] || ![action isEqualToString:@"chat_screenshot"])return nil;
    NSNumber *peer=Integer(parameters[@"peer_id"]),*random=Integer(parameters[@"random_id"]);
    if(!peer || !peer.longLongValue || !random)return nil;
    return @{@"peer_id":peer,@"random_id":random};
}

@interface AresScreenshotScope : NSObject
@property(nonatomic,strong) id client,request;
@property(nonatomic,copy) NSDictionary *identity;
@end
@implementation AresScreenshotScope
@end
static NSString *const ScopeKey=@"AresVK.screenshot.outgoing.scope.v1";

id AresWithScreenshotScope(id client,NSDictionary *identity,id (^body)(void)){
    NSMutableDictionary *thread=NSThread.currentThread.threadDictionary;
    id previous=thread[ScopeKey];
    AresScreenshotScope *scope=[AresScreenshotScope new];scope.client=client;scope.identity=identity;
    // An unrelated nested perform must mask its enclosing request.
    thread[ScopeKey]=scope;
    @try{return body();}
    @finally{if(previous)thread[ScopeKey]=previous;else [thread removeObjectForKey:ScopeKey];}
}
static AresScreenshotScope *Scope(id client){
    AresScreenshotScope *scope=NSThread.currentThread.threadDictionary[ScopeKey];
    return scope.identity && scope.client==client?scope:nil;
}
BOOL AresScreenshotScopeActive(id client){return Scope(client)!=nil;}
BOOL AresScreenshotScopeMatches(id client,id method,id parameters){
    return [Scope(client).identity isEqualToDictionary:AresScreenshotIdentity(method,parameters)];
}
BOOL AresScreenshotRequestHandled(id client,id request){return request && Scope(client).request==request;}
BOOL AresCancelScopedScreenshot(id client,id request,id method,id parameters,id result,
                               void (^cancel)(void),void (^deliver)(dispatch_block_t),void (^handler)(id)){
    AresScreenshotScope *scope=Scope(client);
    if(!scope || !request || !result || !cancel || !deliver || !handler ||
       !AresScreenshotScopeMatches(client,method,parameters))return NO;
    if(scope.request)return scope.request==request;
    // Claim before cancellation or dispatch: either can re-enter native code.
    scope.request=request;
    cancel();
    deliver(^{handler(result);});
    return YES;
}
