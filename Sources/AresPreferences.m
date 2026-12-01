#import "AresPreferences.h"
#import <CoreFoundation/CoreFoundation.h>
static NSString *const PrefKey=@"AresVK.preferences.v1";
static NSDictionary *Defaults(void){return @{@"schema":@1,@"showUnavailable":@YES};}
static BOOL IsBool(id v){return [v isKindOfClass:NSNumber.class] && CFGetTypeID((__bridge CFTypeRef)v)==CFBooleanGetTypeID();}
static BOOL Valid(id v){
    if(![v isKindOfClass:NSDictionary.class])return NO;
    NSDictionary *d=v; id schema=d[@"schema"];
    return d.count==2 && [schema isKindOfClass:NSNumber.class] && !IsBool(schema) && [schema isEqualToNumber:@1] && IsBool(d[@"showUnavailable"]);
}
static BOOL Fail(NSError **error){
    if(error)*error=[NSError errorWithDomain:@"AresVK.Preferences" code:1 userInfo:@{NSLocalizedDescriptionKey:@"Неподдерживаемый файл настроек."}];
    return NO;
}
@implementation AresPreferences { NSUserDefaults *_defaults; }
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {self=[super init];if(self)_defaults=defaults;return self;}
- (NSDictionary *)snapshot {id d=[_defaults objectForKey:PrefKey];return Valid(d)?[d copy]:Defaults();}
- (BOOL)applyJSONData:(NSData *)data error:(NSError **)error {
    if(!data || !data.length || data.length>65536)return Fail(error);
    id obj=[NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if(!Valid(obj))return Fail(error);
    [_defaults setObject:obj forKey:PrefKey];return YES;
}
- (NSData *)exportJSON:(NSError **)error {return [NSJSONSerialization dataWithJSONObject:self.snapshot options:NSJSONWritingPrettyPrinted|NSJSONWritingSortedKeys error:error];}
- (void)reset {[_defaults removeObjectForKey:PrefKey];}
@end
