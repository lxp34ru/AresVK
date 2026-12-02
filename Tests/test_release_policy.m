#import <Foundation/Foundation.h>
#import "AresReleasePolicy.h"
#include <assert.h>
static NSData *JSON(NSDictionary *d){return [NSJSONSerialization dataWithJSONObject:d options:0 error:nil];}
static NSDictionary *Release(NSString *tag){return @{@"tag_name":tag,@"draft":@NO,@"prerelease":@NO,@"html_url":@"https://example.test/untrusted"};}
int main(void){@autoreleasepool{
    assert([AresNewerReleaseTag(JSON(Release(@"v0.4.1"))) isEqual:@"v0.4.1"]);
    assert([AresNewerReleaseTag(JSON(Release(@"0.10.0"))) isEqual:@"0.10.0"]);
    for(NSString *tag in @[@"v0.4.0",@"v0.3.9",@"v0.4.1-rc.1",@"v00.5.0",@"v0.5.0/..",@"v0.5.0\n"])
        assert(!AresNewerReleaseTag(JSON(Release(tag))));
    for(NSString *key in @[@"draft",@"prerelease"]){
        for(id value in @[@YES,@0,@"false",NSNull.null]){
            NSMutableDictionary *d=[Release(@"v1.0.0") mutableCopy];d[key]=value;
            assert(!AresNewerReleaseTag(JSON(d)));
        }
        NSMutableDictionary *d=[Release(@"v1.0.0") mutableCopy];[d removeObjectForKey:key];
        assert(!AresNewerReleaseTag(JSON(d)));
    }
    assert(!AresNewerReleaseTag([NSMutableData dataWithLength:ARES_RELEASE_JSON_LIMIT+1]));
    assert(!AresNewerReleaseTag([@"[]" dataUsingEncoding:NSUTF8StringEncoding]));
    assert(!AresNewerReleaseTag([@"invalid" dataUsingEncoding:NSUTF8StringEncoding]));
    assert([AresReleasePage(@"v0.4.1").absoluteString isEqual:@"https://github.com/lxp34ru/AresVK/releases/tag/v0.4.1"]);
    assert(!AresReleasePage(@"https://example.test"));
    for(NSNumber *code in @[@200,@206,@301,@403,@404,@429,@500]){
        NSHTTPURLResponse *r=[[NSHTTPURLResponse alloc] initWithURL:AresReleaseEndpoint() statusCode:code.integerValue HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"application/json",@"Content-Length":@"100"}];
        assert(AresReleaseResponseAllowed(r)==(code.integerValue==200));
    }
    NSHTTPURLResponse *big=[[NSHTTPURLResponse alloc] initWithURL:AresReleaseEndpoint() statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"application/json",@"Content-Length":@"131073"}];
    assert(!AresReleaseResponseAllowed(big));
    NSHTTPURLResponse *wrong=[[NSHTTPURLResponse alloc] initWithURL:[NSURL URLWithString:@"https://example.test"] statusCode:200 HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type":@"application/json",@"Content-Length":@"100"}];
    assert(!AresReleaseResponseAllowed(wrong));
    puts("PASS: stable release JSON, explicit booleans, fixed origin, bounded response and status policy");
    return 0;
}}
