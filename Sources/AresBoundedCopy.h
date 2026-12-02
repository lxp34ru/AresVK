#ifndef ARES_BOUNDED_COPY_H
#define ARES_BOUNDED_COPY_H
#import <Foundation/Foundation.h>
#include "AresBoundedCopyCore.h"
typedef void (^AresCopyProgressBlock)(uint64_t,uint64_t);
static inline bool AresCopyCancelledBridge(void *context){return [(__bridge NSProgress *)context isCancelled];}
static inline void AresCopyProgressBridge(void *context,uint64_t copied,uint64_t total){
    AresCopyProgressBlock callback=(__bridge AresCopyProgressBlock)context;
    if(callback)callback(copied,total);
}
// Keep the Objective-C objects alive throughout the synchronous C copy.
static inline BOOL AresCopyBounded(int input,NSURL *destination,const struct stat *initial,NSProgress *progress,AresCopyProgressBlock didCopy){
    __attribute__((objc_precise_lifetime)) NSProgress *token=progress;
    __attribute__((objc_precise_lifetime)) AresCopyProgressBlock callback=[didCopy copy];
    return AresCopyBoundedPath(input,destination.fileSystemRepresentation,initial,
        AresCopyCancelledBridge,(__bridge void *)token,AresCopyProgressBridge,(__bridge void *)callback);
}
#endif
