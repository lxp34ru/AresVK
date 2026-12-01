#import "AresDirectAudioPolicy.h"
unsigned long long AresDirectAudioLimit(void){return 512ULL*1024*1024;}
NSURL *AresDirectAudioURL(id value){
    NSString *s=[value isKindOfClass:NSURL.class]?[(NSURL *)value absoluteString]:[value isKindOfClass:NSString.class]?value:nil;
    if(!s.length || s.length>8192 || [s containsString:@"\\"] ||
       [s rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound)return nil;
    NSURLComponents *c=[NSURLComponents componentsWithString:s];
    if(![c.scheme.lowercaseString isEqualToString:@"https"] || !c.host.length || c.user!=nil || c.password!=nil ||
       (c.port && ![c.port isEqualToNumber:@443]) || c.fragment!=nil)return nil;
    NSSet *types=[NSSet setWithArray:@[@"mp3",@"m4a",@"aac",@"wav",@"flac",@"aiff",@"caf",@"opus",@"ogg"]];
    if(![types containsObject:c.path.pathExtension.lowercaseString])return nil;
    return c.URL;
}
BOOL AresDirectAudioResponse(NSHTTPURLResponse *response){
    if(![response isKindOfClass:NSHTTPURLResponse.class] || response.statusCode!=200 || !AresDirectAudioURL(response.URL))return NO;
    long long length=response.expectedContentLength;
    if(length==0 || (length>0 && (unsigned long long)length>AresDirectAudioLimit()))return NO;
    NSString *mime=response.MIMEType.lowercaseString;
    if(!mime.length || [mime containsString:@"mpegurl"] || [mime containsString:@"playlist"])return NO;
    return [mime hasPrefix:@"audio/"] || [mime isEqualToString:@"application/octet-stream"];
}
