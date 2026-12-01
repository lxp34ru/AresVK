#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
// Stable native identity, not a mutable position or a localized label.
NSString * _Nullable AresTabIdentifier(id _Nullable value);
// Empty = native value, one space = hide badge, otherwise custom text.
NSString * _Nullable AresBadgeText(id _Nullable value);
BOOL AresStartupMaySwitch(BOOL defaultSelected,BOOL noModal,BOOL atRoot,BOOL distinctTarget,BOOL nativeAllows);
// Return native-order visible identifiers or nil for any ambiguous/unsafe request.
NSArray<NSString *> * _Nullable AresVisibleTabIDs(NSArray * _Nullable source,NSSet * _Nullable hidden,NSString * _Nullable selected);
// A complete permutation of source identities; hidden items retain their positions.
NSArray<NSString *> * _Nullable AresOrderedVisibleTabIDs(NSArray * _Nullable source,NSArray * _Nullable order,NSSet * _Nullable hidden,NSString * _Nullable selected);
NS_ASSUME_NONNULL_END
