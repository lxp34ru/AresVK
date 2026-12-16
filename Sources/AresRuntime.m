#import "AresRuntime.h"
#import <objc/runtime.h>
#include <string.h>
#include <mach-o/dyld.h>
#include "AresImageGuard.h"
NSString *AresHostUUID(void){
    static NSString *cached;static dispatch_once_t once;
    dispatch_once(&once,^{
        cached=@"";
        const struct mach_header *h=_dyld_get_image_header(0);
        if(!h || h->magic!=MH_MAGIC_64 || h->sizeofcmds>1048576)return;
        uint8_t uuid[16];
        if(!AresReadImageUUID((const uint8_t *)h,sizeof(struct mach_header_64)+(size_t)h->sizeofcmds,uuid))return;
        NSMutableString *s=[NSMutableString stringWithCapacity:32];
        for(unsigned i=0;i<16;i++)[s appendFormat:@"%02x",(unsigned)uuid[i]];
        cached=[s copy];
    });return cached;
}
BOOL AresVerifiedHost(void) {
    // Bundle identity and main Mach-O UUID cannot change within a legitimate process.
    // Avoid repeatedly reading Info.plist on every layout and method probe.
    static BOOL verified;static dispatch_once_t once;
    dispatch_once(&once,^{
        NSDictionary *i=NSBundle.mainBundle.infoDictionary;
        verified=[NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.hvosty.app"] &&
          [i[@"CFBundleShortVersionString"] isEqual:@"1.0.4"] && [i[@"CFBundleVersion"] isEqual:@"29"] &&
          [AresHostUUID() isEqualToString:@"1fb9605646003aad97c14d93bdb85ebe"];
    });
    return verified;
}
AresStatus AresCheckMethod(NSString *className, NSString *selectorName,
                           NSString *expectedEncoding, BOOL classMethod) {
    if (!AresVerifiedHost()) return ARES_HOST_CHANGED;
    if (!className.length || !selectorName.length || !expectedEncoding.length) return ARES_INIT_FAILED;
    Class c=objc_lookUpClass(className.UTF8String);
    if (!c) return ARES_CLASS_MISSING;
    SEL s=NSSelectorFromString(selectorName);
    Method m=classMethod?class_getClassMethod(c,s):class_getInstanceMethod(c,s);
    if (!m) return ARES_METHOD_MISSING;
    const char *encoding=method_getTypeEncoding(m);
    if (!encoding || strcmp(encoding,expectedEncoding.UTF8String)) return ARES_ABI_CHANGED;
    return ARES_READY;
}

static BOOL ImageUUIDMatches(const struct mach_header *header,NSString *expectedUUID){
    if(!header || header->magic!=MH_MAGIC_64 || header->sizeofcmds>1048576)return NO;
    uint8_t uuid[16];
    if(!AresReadImageUUID((const uint8_t *)header,sizeof(struct mach_header_64)+(size_t)header->sizeofcmds,uuid))return NO;
    NSMutableString *value=[NSMutableString stringWithCapacity:32];
    for(unsigned j=0;j<16;j++)[value appendFormat:@"%02x",(unsigned)uuid[j]];
    return [value isEqualToString:expectedUUID];
}
BOOL AresVerifiedFrameworkImage(NSString *frameworkSuffix,NSString *expectedUUID){
    if(!AresVerifiedHost() || !frameworkSuffix.length || expectedUUID.length!=32)return NO;
    NSString *suffix=[@"/" stringByAppendingString:frameworkSuffix];
    BOOL found=NO;
    for(uint32_t i=0;i<_dyld_image_count();i++){
        const char *path=_dyld_get_image_name(i);
        if(!path || ![[NSString stringWithUTF8String:path] hasSuffix:suffix])continue;
        if(found || !ImageUUIDMatches(_dyld_get_image_header(i),expectedUUID))return NO;
        found=YES;
    }
    return found;
}
BOOL AresVerifiedClassImage(Class cls,NSString *frameworkSuffix,NSString *expectedUUID){
    if(!AresVerifiedHost() || !cls || !frameworkSuffix.length || expectedUUID.length!=32)return NO;
    const char *path=class_getImageName(cls);if(!path)return NO;
    NSString *name=[NSString stringWithUTF8String:path];
    if(![name hasSuffix:[@"/" stringByAppendingString:frameworkSuffix]])return NO;
    for(uint32_t i=0;i<_dyld_image_count();i++){
        const char *image=_dyld_get_image_name(i);
        if(!image || strcmp(image,path))continue;
        return ImageUUIDMatches(_dyld_get_image_header(i),expectedUUID);
    }
    return NO;
}
