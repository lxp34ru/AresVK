#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
unsigned long long AresPhotoFileLimit(void);
BOOL AresPhotoResponseAllowed(NSHTTPURLResponse * _Nullable response,NSURL *source);
BOOL AresPhotoDimensionsAllowed(unsigned long long width,unsigned long long height);
BOOL AresPhotoFileValid(NSURL *url,NSString *mime);
NSString * _Nullable AresPhotoFileExtension(NSString *mime);
NS_ASSUME_NONNULL_END
