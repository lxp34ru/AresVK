#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Exact, localized labels, limited to a separately verified host screen.
NSString * _Nullable AresVisibilityKeyForTitle(NSString * _Nullable title,BOOL search);
NSString * _Nullable AresVisibilityMatchLabels(NSArray<NSString *> *labels,BOOL search);
NSArray<NSString *> *AresVisibilityKeys(BOOL search);
NS_ASSUME_NONNULL_END
