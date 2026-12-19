#import <Foundation/Foundation.h>
#import "AresScreenshotPolicy.h"
#include <assert.h>
#include <limits.h>
#include <math.h>
#include <stdatomic.h>
#include <stdio.h>

static NSString *const MethodName=@"messages.sendService";
static NSDictionary *Params(id peer,id random){return @{@"action_type":@"chat_screenshot",@"peer_id":peer,@"random_id":random};}

static void Classification(void){
    for(id peer in @[@1,@(-1),@2000000001,@(LLONG_MAX),@(LLONG_MIN),@"1",@"-1",@"2000000001",@"9223372036854775807",@"-9223372036854775808"]){
        for(id random in @[@0,@1,@(-1),@(LLONG_MAX),@(LLONG_MIN),@"0",@"1",@"-1",@"9223372036854775807",@"-9223372036854775808"]){
            NSDictionary *identity=AresScreenshotIdentity(MethodName,Params(peer,random));
            assert(identity && [identity[@"peer_id"] longLongValue]==[peer longLongValue]);
            assert([identity[@"random_id"] longLongValue]==[random longLongValue]);
        }
    }
    NSArray *invalid=@[NSNull.null,@YES,@NO,@1.5,@(NAN),@(INFINITY),@(ULLONG_MAX),
        [NSDecimalNumber decimalNumberWithString:@"1"],@[],@{},@"",@"-",@"+1",@"01",@"-0",@"-01",@" 1",@"1 ",@"1.0",@"1e2",@"１",@"١",@"9223372036854775808",@"-9223372036854775809",@"999999999999999999999"];
    for(id value in invalid){
        assert(!AresScreenshotIdentity(MethodName,Params(value,@1)));
        assert(!AresScreenshotIdentity(MethodName,Params(@1,value)));
    }
    assert(!AresScreenshotIdentity(MethodName,Params(@0,@1)));
    assert(!AresScreenshotIdentity(MethodName,Params(@"0",@1)));
    assert(!AresScreenshotIdentity(nil,Params(@1,@1)));
    assert(!AresScreenshotIdentity(MethodName,nil));
    for(id method in @[@"messages.send",@"messages.setActivity",@"messages.markAsRead",@"execute",@"stats.trackEvents",@"Messages.sendService",@"messages.sendService ",@1,NSNull.null])
        assert(!AresScreenshotIdentity(method,Params(@1,@1)));
    for(id action in @[@"typing",@"audiomessage",@"read",@"chat_screenrecord",@"CHAT_SCREENSHOT",@"chat_screenshot ",NSNull.null,@1]){
        NSMutableDictionary *parameters=[Params(@1,@1) mutableCopy];parameters[@"action_type"]=action;
        assert(!AresScreenshotIdentity(MethodName,parameters));
    }
    NSMutableDictionary *parameters=[Params(@1,@1) mutableCopy];
    [parameters removeObjectForKey:@"random_id"];assert(!AresScreenshotIdentity(MethodName,parameters));
    parameters=[Params(@1,@1) mutableCopy];parameters[@"unexpected"]=@1;
    assert(!AresScreenshotIdentity(MethodName,parameters));
    puts("PASS: screenshot service identity, 100 integer representations and negative event/scalar boundaries");
}

static void ScopeAndCompletion(void){
    NSObject *client=[NSObject new],*otherClient=[NSObject new],*request=[NSObject new],*otherRequest=[NSObject new],*result=[NSObject new];
    NSDictionary *parameters=Params(@2000000001,@(-55));
    NSDictionary *identity=AresScreenshotIdentity(MethodName,parameters);
    __block unsigned cancellations=0,deliveries=0,callbacks=0;
    __block dispatch_block_t pending=nil;
    void (^cancel)(void)=^{cancellations++;};
    void (^deliver)(dispatch_block_t)=^(dispatch_block_t completion){deliveries++;pending=[completion copy];};
    void (^handler)(id)=^(id value){assert(value==result);callbacks++;};
    assert(!AresCancelScopedScreenshot(client,request,MethodName,parameters,result,cancel,deliver,handler));
    assert(!AresScreenshotScopeActive(client));
    id returned=AresWithScreenshotScope(client,identity,^id{
        assert(AresScreenshotScopeActive(client) && !AresScreenshotScopeActive(otherClient));
        assert(!AresCancelScopedScreenshot(otherClient,request,MethodName,parameters,result,cancel,deliver,handler));
        assert(!AresCancelScopedScreenshot(client,request,MethodName,Params(@2,@(-55)),result,cancel,deliver,handler));
        assert(!AresCancelScopedScreenshot(client,request,MethodName,Params(@2000000001,@56),result,cancel,deliver,handler));
        assert(!AresCancelScopedScreenshot(client,request,@"messages.send",parameters,result,cancel,deliver,handler));
        AresWithScreenshotScope(client,nil,^id{
            assert(!AresScreenshotScopeActive(client));
            assert(!AresCancelScopedScreenshot(client,request,MethodName,parameters,result,cancel,deliver,handler));
            return nil;
        });
        assert(AresScreenshotScopeActive(client));
        @try{
            AresWithScreenshotScope(otherClient,identity,^id{
                assert(!AresScreenshotScopeActive(client) && AresScreenshotScopeActive(otherClient));
                @throw [NSException exceptionWithName:@"AresFixtureException" reason:nil userInfo:nil];
            });
            assert(!"Expected fixture exception");
        }@catch(NSException *exception){assert([exception.name isEqualToString:@"AresFixtureException"]);}
        assert(AresScreenshotScopeActive(client) && !AresScreenshotScopeActive(otherClient));
        assert(AresCancelScopedScreenshot(client,request,MethodName,Params(@"2000000001",@"-55"),result,cancel,deliver,handler));
        assert(AresScreenshotRequestHandled(client,request));
        assert(AresCancelScopedScreenshot(client,request,MethodName,parameters,result,cancel,deliver,handler));
        assert(!AresScreenshotScopeMatches(client,@"messages.send",parameters));
        assert(!AresCancelScopedScreenshot(client,request,@"messages.send",parameters,result,cancel,deliver,handler));
        assert(!AresCancelScopedScreenshot(client,request,MethodName,Params(@2,@(-55)),result,cancel,deliver,handler));
        assert(!AresCancelScopedScreenshot(client,otherRequest,MethodName,parameters,result,cancel,deliver,handler));
        assert(cancellations==1 && deliveries==1 && callbacks==0);
        return request;
    });
    assert(returned==request && !AresScreenshotScopeActive(client) && !AresScreenshotRequestHandled(client,request));
    assert(pending && callbacks==0);pending();pending=nil;
    assert(cancellations==1 && deliveries==1 && callbacks==1);
    // Exceptions also remove the outermost scope; a later request must forward.
    @try{AresWithScreenshotScope(client,identity,^id{@throw [NSException exceptionWithName:@"Outer" reason:nil userInfo:nil];});}
    @catch(NSException *exception){assert([exception.name isEqualToString:@"Outer"]);}
    assert(!AresScreenshotScopeActive(client));
    assert(!AresCancelScopedScreenshot(client,request,MethodName,parameters,result,cancel,deliver,handler));
    puts("PASS: exact receiver/request, changed identity, nested masking, exceptions, deferred single completion and original return object");
}

static void ReentrantAndConcurrent(void){
    NSObject *client=[NSObject new],*request=[NSObject new],*result=[NSObject new];
    NSDictionary *parameters=Params(@1,@1),*identity=AresScreenshotIdentity(MethodName,parameters);
    __block unsigned cancels=0,callbacks=0;
    void (^deliver)(dispatch_block_t)=^(dispatch_block_t completion){completion();};
    void (^handler)(id)=^(id value){assert(value==result);callbacks++;};
    AresWithScreenshotScope(client,identity,^id{
        assert(AresCancelScopedScreenshot(client,request,MethodName,parameters,result,^{
            cancels++;
            assert(AresScreenshotRequestHandled(client,request));
            assert(AresCancelScopedScreenshot(client,request,MethodName,parameters,result,^{assert(!"Repeated cancellation");},deliver,handler));
        },deliver,handler));
        return nil;
    });
    assert(cancels==1 && callbacks==1);
    dispatch_queue_t workers=dispatch_get_global_queue(QOS_CLASS_USER_INITIATED,0);
    // An enclosing scope on this thread must not leak into worker threads.
    AresWithScreenshotScope(client,identity,^id{
        dispatch_group_t group=dispatch_group_create();
        dispatch_group_async(group,workers,^{assert(!AresScreenshotScopeActive(client));});
        assert(dispatch_group_wait(group,dispatch_time(DISPATCH_TIME_NOW,5*NSEC_PER_SEC))==0);
        return nil;
    });
    __block atomic_uint completed;atomic_init(&completed,0);
    dispatch_apply(1000,workers,^(size_t index){@autoreleasepool{
        NSObject *ownRequest=[NSObject new];NSDictionary *own=Params(@1,@(index));
        AresWithScreenshotScope(client,AresScreenshotIdentity(MethodName,own),^id{
            assert(AresScreenshotScopeActive(client));
            assert(AresCancelScopedScreenshot(client,ownRequest,MethodName,own,result,^{},deliver,^(id value){
                assert(value==result);atomic_fetch_add(&completed,1);
            }));
            return nil;
        });
        assert(!AresScreenshotScopeActive(client));
    }});
    assert(atomic_load(&completed)==1000 && !AresScreenshotScopeActive(client));
    puts("PASS: synchronous reentry, cross-thread exclusion and 1000 concurrent scoped cancellations without duplicate callbacks");
}
static void DeferredOwnership(void){
    NSObject *__weak weakClient=nil;
    NSObject *__weak weakRequest=nil;
    NSObject *__weak weakResult=nil;
    __block dispatch_block_t pending=nil;
    __block unsigned callbacks=0;
    @autoreleasepool{
        NSObject *client=[NSObject new],*request=[NSObject new],*result=[NSObject new];
        weakClient=client;weakRequest=request;weakResult=result;
        NSDictionary *parameters=Params(@1,@1);
        AresWithScreenshotScope(client,AresScreenshotIdentity(MethodName,parameters),^id{
            assert(AresCancelScopedScreenshot(client,request,MethodName,parameters,result,^{},^(dispatch_block_t completion){
                pending=[completion copy];
            },^(id value){assert(value);callbacks++;}));
            return nil;
        });
    }
    BOOL clientAlive,requestAlive,resultAlive;
    @autoreleasepool{
        clientAlive=weakClient!=nil;requestAlive=weakRequest!=nil;resultAlive=weakResult!=nil;
    }
    fprintf(stderr,"Deferred fixture ownership: client=%d request=%d result=%d pending=%d callbacks=%u\n",
            clientAlive,requestAlive,resultAlive,pending!=nil,callbacks);
    assert(!clientAlive && !requestAlive && resultAlive && pending && !callbacks);
    pending();pending=nil;
    assert(callbacks==1 && !weakResult);
    puts("PASS: scope releases its receiver/request and deferred result survives only until completion");
}
int main(void){@autoreleasepool{Classification();ScopeAndCompletion();ReentrantAndConcurrent();DeferredOwnership();}return 0;}
