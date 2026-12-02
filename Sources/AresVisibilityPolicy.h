#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Exact, localized labels, limited to a separately verified host screen.
NSString * _Nullable AresVisibilityKeyForTitle(NSString * _Nullable title,BOOL search);
NSString * _Nullable AresVisibilityMatchLabels(NSArray<NSString *> *labels,BOOL search);
NSArray<NSString *> *AresVisibilityKeys(BOOL search);
// A stale owned row must never swallow the new native action.
BOOL AresMenuSelectionMatches(NSString * _Nullable leasedKey,NSArray<NSString *> *labels,
    BOOL currentOwner,BOOL owned,BOOL enabled,BOOL hidden);
NS_ASSUME_NONNULL_END
