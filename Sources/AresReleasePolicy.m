#import "AresReleasePolicy.h"
#import "AresReleaseVersion.h"
#import <CoreFoundation/CoreFoundation.h>
static BOOL FalseBoolean(id value){
    return [value isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID() && ![value boolValue];
}
static NSData *TagBytes(id tag){
    if(![tag isKindOfClass:NSString.class] || [tag length]>30)return nil;
    return [tag dataUsingEncoding:NSASCIIStringEncoding allowLossyConversion:NO];
}
NSString *AresNewerReleaseTag(NSData *data){
    if(![data isKindOfClass:NSData.class] || !data.length || data.length>ARES_RELEASE_JSON_LIMIT)return nil;
    id object=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if(![object isKindOfClass:NSDictionary.class] || !FalseBoolean(object[@"draft"]) || !FalseBoolean(object[@"prerelease"]))return nil;
    NSString *tag=object[@"tag_name"];NSData *bytes=TagBytes(tag);
    if(!bytes || AresCompareStableVersions(bytes.bytes,bytes.length,ARES_RELEASE_VERSION,sizeof(ARES_RELEASE_VERSION)-1)!=1)return nil;
    return tag;
}
NSURL *AresReleasePage(NSString *tag){
    NSData *bytes=TagBytes(tag);uint32_t fields[3];
    if(!bytes || !AresParseStableVersion(bytes.bytes,bytes.length,fields))return nil;
    // Ignore any link/asset supplied by the release JSON.
    return [NSURL URLWithString:[@"https://github.com/lxp34ru/AresVK/releases/tag/" stringByAppendingString:tag]];
}
NSURL *AresReleaseEndpoint(void){return [NSURL URLWithString:@"https://api.github.com/repos/lxp34ru/AresVK/releases/latest"];}
BOOL AresReleaseResponseAllowed(NSURLResponse *response){
    if(![response isKindOfClass:NSHTTPURLResponse.class] || ![response.URL isEqual:AresReleaseEndpoint()])return NO;
    NSHTTPURLResponse *http=(id)response;
    long long length=http.expectedContentLength;
    return http.statusCode==200 && (length==-1 || (length>0 && length<=ARES_RELEASE_JSON_LIMIT)) &&
        ([http.MIMEType.lowercaseString isEqual:@"application/json"] || [http.MIMEType.lowercaseString isEqual:@"application/vnd.github+json"]);
}
