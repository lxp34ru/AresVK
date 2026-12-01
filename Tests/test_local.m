#import <Foundation/Foundation.h>
#import "AresPreferences.h"
#import "AresLinks.h"
#import "AresCategories.h"
#include <assert.h>
void TestAudioExport(void);
static NSData *J(NSString *s){return [s dataUsingEncoding:NSUTF8StringEncoding];}
int main(void){@autoreleasepool{
    NSString *suite=[@"AresVK.Tests." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:suite];
    [ud setObject:@"host-value" forKey:@"host.test"];
    AresPreferences *p=[[AresPreferences alloc] initWithDefaults:ud];
    assert([p.snapshot[@"showUnavailable"] boolValue]);
    assert([p applyJSONData:J(@"{\"schema\":1,\"showUnavailable\":false}") error:nil]);
    assert(![p.snapshot[@"showUnavailable"] boolValue]);
    for(NSString *s in @[@"{}",@"[]",@"null",@"{\"schema\":2,\"showUnavailable\":true}",@"{\"schema\":true,\"showUnavailable\":false}",@"{\"schema\":1,\"showUnavailable\":1}",@"{\"schema\":1,\"showUnavailable\":true,\"token\":\"x\"}",@"not json"]){
        assert(![p applyJSONData:J(s) error:nil]);assert(![p.snapshot[@"showUnavailable"] boolValue]);
    }
    assert(![p applyJSONData:[NSMutableData dataWithLength:65537] error:nil]);
    NSData *round=[p exportJSON:nil];assert(round);
    [p reset];assert([p.snapshot[@"showUnavailable"] boolValue]);
    assert([p applyJSONData:round error:nil]);assert(![p.snapshot[@"showUnavailable"] boolValue]);
    [p reset];assert([[ud objectForKey:@"host.test"] isEqual:@"host-value"]);
    for(NSString *s in @[@"https://vk.com/id1",@"https://m.vk.ru/wall1_2",@" https://VK.com/ "])assert(AresPublicVKURL(s));
    for(NSString *s in @[@"http://vk.com",@"javascript:alert(1)",@"https://vk.com.evil.example",@"https://vk.com@evil.example",@"https://user@vk.com",@"https://vk.com:444",@"https://vk.com\\@evil.example",@"file:///tmp/x",@""])assert(!AresPublicVKURL(s));
    assert(AresCategories().count==5);
    NSMutableSet *groups=[NSMutableSet set];
    for(NSString *c in AresCategories())for(NSString *g in AresSections(c)){assert(![groups containsObject:g]);[groups addObject:g];assert([AresCategoryForGroup(g) isEqual:c]);}
    assert(groups.count==10);assert(!AresCategoryForGroup(@"unknown"));
    puts("PASS: five categories, ten unique subgroups, no orphan group");
    [ud removePersistentDomainForName:suite];
    puts("PASS: preferences schema, rejection, roundtrip, reset isolation, URL validation");
    TestAudioExport();
}return 0;}
