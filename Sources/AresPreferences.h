#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
@interface AresPreferences : NSObject
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
- (NSDictionary<NSString *,id> *)snapshot;
- (BOOL)applyJSONData:(NSData *)data error:(NSError **)error;
- (nullable NSData *)exportJSON:(NSError **)error;
- (void)reset;
@end
NS_ASSUME_NONNULL_END
