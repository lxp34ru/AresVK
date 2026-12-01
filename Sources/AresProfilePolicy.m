#import "AresProfilePolicy.h"
NSURL *AresProfileImageURL(id value){
    NSString *s=[value isKindOfClass:NSURL.class]?[(NSURL *)value absoluteString]:[value isKindOfClass:NSString.class]?value:nil;
    if(!s.length || s.length>8192 || [s containsString:@"\\"] || [s rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound)return nil;
    NSURLComponents *c=[NSURLComponents componentsWithString:s];
    if(![c.scheme.lowercaseString isEqualToString:@"https"] || !c.host.length || c.user!=nil || c.password!=nil || c.fragment!=nil ||
       (c.port && ![c.port isEqualToNumber:@443]))return nil;
    // The address must be the exact already-loaded native photo variant, never a constructed access URL.
    return c.URL;
}
NSString *AresProfileIdentifier(id value){
    NSString *s=[value isKindOfClass:NSNumber.class]?[(NSNumber *)value stringValue]:[value isKindOfClass:NSString.class]?value:nil;
    if(!s.length || s.length>19 || [s isEqualToString:@"0"] || [s hasPrefix:@"0"])return nil;
    for(NSUInteger i=0;i<s.length;i++){unichar ch=[s characterAtIndex:i];if(ch<'0' || ch>'9')return nil;}
    return s;
}
NSString *AresProfilePlatformText(BOOL visible,BOOL mobile,BOOL vkMe){
    if(!visible)return nil;
    if(vkMe)return @"VK Мессенджер";
    if(mobile)return @"Мобильное устройство";
    // The host's mobile flag does not distinguish Android from iOS or desktop browser from desktop app.
    return @"Точная платформа не указана";
}

BOOL AresProfilePhotoEligible(BOOL verified,BOOL hidden,BOOL placeholder,BOOL donut,BOOL restricted,BOOL blurred){
    return verified && !hidden && !placeholder && !donut && !restricted && !blurred;
}
