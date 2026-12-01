#import "AresCategories.h"
NSArray<NSString *> *AresCategories(void){return @[@"Общие",@"Интерфейс",@"Приватность",@"Сообщения",@"Музыка и медиа"];}
NSArray<NSString *> *AresSections(NSString *category){
    if([category isEqualToString:@"Общие"])return @[@"Общие",@"Прочее"];
    if([category isEqualToString:@"Интерфейс"])return @[@"Интерфейс",@"Лента",@"Поиск",@"Профили"];
    if([category isEqualToString:@"Приватность"])return @[@"Приватность"];
    if([category isEqualToString:@"Сообщения"])return @[@"Сообщения"];
    if([category isEqualToString:@"Музыка и медиа"])return @[@"Музыка",@"Медиа"];
    return @[];
}
NSString *AresCategoryForGroup(NSString *group){
    for(NSString *c in AresCategories())if([AresSections(c) containsObject:group])return c;
    return nil;
}
