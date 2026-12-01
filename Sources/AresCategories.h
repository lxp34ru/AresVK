#import <Foundation/Foundation.h>
NS_ASSUME_NONNULL_BEGIN
NSArray<NSString *> *AresCategories(void);
NSArray<NSString *> *AresSections(NSString *category);
NSString * _Nullable AresCategoryForGroup(NSString *group);
NS_ASSUME_NONNULL_END
