#import "AresLinks.h"
NSURL *AresPublicVKURL(NSString *text){
    NSString *s=[text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if(!s.length || s.length>4096 || [s rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound || [s containsString:@"\\"])return nil;
    NSURLComponents *c=[NSURLComponents componentsWithString:s];
    if(![c.scheme.lowercaseString isEqualToString:@"https"] || c.user!=nil || c.password!=nil || c.port!=nil)return nil;
    NSSet *allowed=[NSSet setWithArray:@[@"vk.com",@"www.vk.com",@"m.vk.com",@"vk.ru",@"www.vk.ru",@"m.vk.ru"]];
    if(!c.host || ![allowed containsObject:c.host.lowercaseString])return nil;
    return c.URL;
}

NSURL *AresExternalWebURL(id value){
    NSString *s=[value isKindOfClass:NSURL.class]?[(NSURL *)value absoluteString]:[value isKindOfClass:NSString.class]?value:nil;
    if(!s.length || s.length>4096 || [s containsString:@"\\"] || [s rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound)return nil;
    NSURLComponents *c=[NSURLComponents componentsWithString:s];
    NSString *scheme=c.scheme.lowercaseString,*host=c.host.lowercaseString;
    if(![@[@"https",@"http"] containsObject:scheme] || !host.length || c.user!=nil || c.password!=nil || c.port!=nil)return nil;
    if([host hasSuffix:@"."])host=[host substringToIndex:host.length-1];
    for(NSString *domain in @[@"vk.com",@"vk.ru",@"vkontakte.ru",@"vk.me",@"vk.cc",@"vkvideo.ru",@"vkvideo.com",@"vkplay.ru",@"mail.ru",@"ok.ru"]){
        if([host isEqualToString:domain] || [host hasSuffix:[@"." stringByAppendingString:domain]])return nil;
    }
    return c.URL;
}
