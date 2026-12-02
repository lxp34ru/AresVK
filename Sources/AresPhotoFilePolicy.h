#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
unsigned long long AresPhotoFileLimit(void);
BOOL AresPhotoResponseAllowed(NSHTTPURLResponse * _Nullable response,NSURL *source);
BOOL AresPhotoReceivedLengthAllowed(int64_t received,int64_t declared);
BOOL AresPhotoDimensionsAllowed(unsigned long long width,unsigned long long height);
BOOL AresPhotoFileValid(NSURL *url,NSString *mime);
NSString * _Nullable AresPhotoFileExtension(NSString *mime);
NSUInteger AresPhotoBatchLimit(void);
unsigned long long AresPhotoBatchByteLimit(void);
BOOL AresPhotoBatchURLsAllowed(NSArray * _Nullable urls);
BOOL AresPhotoBatchCanAppend(unsigned long long accumulated,unsigned long long next);
BOOL AresStoryPhotoPolicy(BOOL canSee,BOOL canEdit,BOOL hasPhoto,BOOL hasVideo,unsigned prohibitedFlags);
NS_ASSUME_NONNULL_END
