#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
NSString * _Nullable AresCopyablePostText(id _Nullable value,BOOL editable,BOOL visible);
BOOL AresPostTextStillMatches(NSString * _Nullable snapshot,id _Nullable current,BOOL editable,BOOL visible);
BOOL AresPostImageSizeAllowed(double width,double height,double scale);
NS_ASSUME_NONNULL_END
