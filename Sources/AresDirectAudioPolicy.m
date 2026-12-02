#import "AresDirectAudioPolicy.h"
#import "AresMediaRetryPolicy.h"
#import "AresMediaHTTPPolicy.h"
unsigned long long AresDirectAudioLimit(void){return 512ULL*1024*1024;}
unsigned long long AresAudioKindLimit(AresAudioKind kind){
    switch(kind){
        case AresAudioKindMusic:case AresAudioKindClip:return AresDirectAudioLimit();
        case AresAudioKindVoice:return 64ULL*1024*1024;
        default:return 0;
    }
}
BOOL AresAudioExportEligible(AresAudioKind kind,BOOL verifiedContext,BOOL canExport,BOOL restricted,BOOL protectedContent){
    return AresAudioKindLimit(kind)>0 && verifiedContext && canExport && !restricted && !protectedContent;
}
BOOL AresAudioReceivedLengthAllowed(AresAudioKind kind,int64_t received,int64_t declared){
    return AresMediaLengthAllowed(received,declared,AresAudioKindLimit(kind));
}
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
static BOOL DirectResponse(NSHTTPURLResponse *response,BOOL voice){
    if(![response isKindOfClass:NSHTTPURLResponse.class] || response.statusCode!=200 || !AresDirectAudioURL(response.URL))return NO;
    if(!AresMediaIdentityResponse(response))return NO;
    long long length=response.expectedContentLength;
    if(length< -1 || length==0 || (length>0 && (unsigned long long)length>AresDirectAudioLimit()))return NO;
    NSString *mime=response.MIMEType.lowercaseString;
    if(!mime.length || [mime containsString:@"mpegurl"] || [mime containsString:@"playlist"])return NO;
    NSString *ext=response.URL.pathExtension.lowercaseString;
    return [mime hasPrefix:@"audio/"] || [mime isEqualToString:@"application/octet-stream"] ||
        (voice && [mime isEqualToString:@"application/ogg"] && ([ext isEqualToString:@"ogg"] || [ext isEqualToString:@"opus"]));
}
BOOL AresDirectAudioResponse(NSHTTPURLResponse *response){return DirectResponse(response,NO);}

BOOL AresDirectAudioResponseForSource(NSHTTPURLResponse *response,NSURL *source){
    return AresDirectAudioURL(source)!=nil && AresDirectAudioResponse(response) && [response.URL isEqual:source];
}

BOOL AresAudioResponseForKind(NSHTTPURLResponse *response,NSURL *source,AresAudioKind kind){
    unsigned long long limit=AresAudioKindLimit(kind);
    if(!limit || !AresDirectAudioURL(source) || !DirectResponse(response,kind==AresAudioKindVoice) || ![response.URL isEqual:source])return NO;
    long long length=response.expectedContentLength;
    return length==-1 || (length>0 && (uint64_t)length<=limit);
}

#include <math.h>
BOOL AresAudioCapacityEnough(unsigned long long available,unsigned long long bytes,unsigned copies){
    const unsigned long long reserve=32ULL*1024*1024;
    if(!bytes || bytes>AresDirectAudioLimit() || copies<1 || copies>2)return NO;
    return available>=reserve && (available-reserve)/copies>=bytes;
}
BOOL AresAudioMayRetry(NSError *error,unsigned attempts,BOOL active,BOOL policyFailure){
    return AresMediaMayRetry(error,attempts,active,policyFailure,NO);
}
BOOL AresAudioProgressDue(double last,double now,BOOL complete){
    if(!isfinite(last) || !isfinite(now) || last<0 || now<0 || now<last)return NO;
    return complete || last==0 || now-last>=0.25;
}
