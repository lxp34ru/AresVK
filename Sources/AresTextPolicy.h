#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
NSString * _Nullable AresCopyablePostText(id _Nullable value,BOOL editable,BOOL visible);
BOOL AresPostTextStillMatches(NSString * _Nullable snapshot,id _Nullable current,BOOL editable,BOOL visible);
BOOL AresPostImageSizeAllowed(double width,double height,double scale);
NSString * _Nullable AresRepostCopyText(id _Nullable value,BOOL hasExpandFade,BOOL visible);
NSString * _Nullable AresTranslatablePostText(id _Nullable value,BOOL visible);
// Text already supplied by a native, user-chosen message translation action.
NSString * _Nullable AresChatTranslationText(id _Nullable value,int64_t cmid,int64_t peer,BOOL visible);
NS_ASSUME_NONNULL_END
