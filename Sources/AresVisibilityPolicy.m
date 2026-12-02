#import "AresVisibilityPolicy.h"
static NSArray<NSArray<NSString *> *> *Rows(BOOL search){
    return search?@[
        @[@"DiscNoMain",@"Все",@"All" ],
        @[@"DiscNoAudios",@"Музыка",@"Music" ],
        @[@"DiscNoClips",@"Клипы",@"Clips" ],
        @[@"DiscNoGames",@"Игры",@"Games" ],
        @[@"DiscNoGoods",@"Товары",@"Goods" ],
        @[@"DiscNoGroups",@"Сообщества",@"Communities" ],
        @[@"DiscNoMiniApps",@"Сервисы",@"Services" ],
        @[@"DiscNoNews",@"Новости",@"News" ],
        @[@"DiscNoPeople",@"Люди",@"People" ],
        @[@"DiscNoVideos",@"Видео",@"Videos" ]
    ]:@[
        @[@"RemoveDocs",@"Файлы",@"Files" ],
        @[@"RemoveFaves",@"Закладки",@"Bookmarks" ],
        @[@"RemoveQrScan",@"Вход через QR-код",@"Sign In With QR Code" ],
        @[@"RemoveSupport",@"Поддержка",@"Support" ],
        @[@"RemoveSecurity",@"VK ID",@"VK ID" ],
        @[@"RemoveVKPay",@"VK Pay",@"VK Pay" ]
    ];
}
NSArray<NSString *> *AresVisibilityKeys(BOOL search){
    NSMutableArray *out=[NSMutableArray array];
    for(NSArray *row in Rows(search))[out addObject:row[0]];
    return [out copy];
}
NSString *AresVisibilityKeyForTitle(NSString *title,BOOL search){
    if(![title isKindOfClass:NSString.class] || !title.length || title.length>80)return nil;
    NSString *clean=[title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    for(NSArray *row in Rows(search)){
        if([clean caseInsensitiveCompare:row[1]]==NSOrderedSame || [clean caseInsensitiveCompare:row[2]]==NSOrderedSame)return row[0];
    }
    return nil;
}
NSString *AresVisibilityMatchLabels(NSArray<NSString *> *labels,BOOL search){
    NSString *key=nil;
    for(NSString *label in labels){
        NSString *candidate=AresVisibilityKeyForTitle(label,search);
        if(!candidate)continue;
        if(key && ![key isEqualToString:candidate])return nil;
        key=candidate;
    }
    return key;
}

BOOL AresMenuSelectionMatches(NSString *leasedKey,NSArray<NSString *> *labels,BOOL currentOwner,BOOL owned,BOOL enabled,BOOL hidden){
    if(!currentOwner || !owned || !enabled || !hidden || ![AresVisibilityKeys(NO) containsObject:leasedKey?:@""])return NO;
    return [AresVisibilityMatchLabels(labels,NO) isEqualToString:leasedKey];
}
