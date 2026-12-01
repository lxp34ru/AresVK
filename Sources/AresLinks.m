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
