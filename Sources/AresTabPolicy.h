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
// Local-only, versioned stable-ID layout; no account or native object data.
NSDictionary * _Nullable AresReadTabLayout(NSUserDefaults *defaults);
NSDictionary * _Nullable AresTabLayoutForSource(id _Nullable value,NSArray * _Nullable source,NSString * _Nullable selected);
BOOL AresStoreTabLayout(NSUserDefaults *defaults,NSArray *source,NSArray *order,NSSet *hidden,NSString *selected);
void AresResetTabLayout(NSUserDefaults *defaults);
NS_ASSUME_NONNULL_END
