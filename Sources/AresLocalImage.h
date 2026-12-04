#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Snapshots a user-selected regular image and returns a bounded PNG thumbnail.
NSData * _Nullable AresReadLocalPNG(NSURL *url, NSUInteger maximumSide, NSUInteger maximumOutput);
NS_ASSUME_NONNULL_END
