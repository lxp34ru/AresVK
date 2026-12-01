#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
NSArray<NSString *> *AresPersistedVisualFeatureKeys(void);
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
