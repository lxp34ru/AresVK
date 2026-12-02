#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
NSArray<NSString *> *AresPersistedVisualFeatureKeys(void);
// Bounded snapshot of a picked local settings file; no mapped data or symlink traversal of the final component.
NSData * _Nullable AresReadPreferencesFile(NSURL *url);
@interface AresPreferences : NSObject
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
- (NSDictionary<NSString *,id> *)snapshot;
- (BOOL)applyJSONData:(NSData *)data error:(NSError **)error;
- (nullable NSData *)exportJSON:(NSError **)error;
- (void)setShowUnavailable:(BOOL)value;
- (BOOL)setVisualFeature:(NSString *)key enabled:(BOOL)enabled;
- (NSSet<NSString *> *)visualFeatures;
- (void)reset;
@end
NS_ASSUME_NONNULL_END
