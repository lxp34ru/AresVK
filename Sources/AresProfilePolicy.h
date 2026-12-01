#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
NSURL * _Nullable AresProfileImageURL(id _Nullable value);
NSString * _Nullable AresProfileIdentifier(id _Nullable value);
NSString * _Nullable AresProfilePlatformText(BOOL visible,BOOL mobile,BOOL vkMe);
BOOL AresProfilePhotoEligible(BOOL verified,BOOL hidden,BOOL placeholder,BOOL donut,BOOL restricted,BOOL blurred);
NS_ASSUME_NONNULL_END
