#import "AresTabPolicy.h"
#include "AresTabOrder.h"
NSString *AresTabIdentifier(id value){
    if(![value isKindOfClass:NSString.class])return nil;
    NSString *s=value;if(!s.length || s.length>96)return nil;
    for(NSUInteger i=0;i<s.length;i++){
        unichar c=[s characterAtIndex:i];
        if(!((c>='a'&&c<='z')||(c>='A'&&c<='Z')||(c>='0'&&c<='9')||c=='.'||c=='_'||c=='-'))return nil;
    }
    return [s copy];
}
NSString *AresBadgeText(id value){
    if(![value isKindOfClass:NSString.class])return nil;
    NSString *s=value;if(s.length>16 || [s rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound)return nil;
    if(s.length && ![s isEqualToString:@" "] && ![s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)return nil;
    return [s copy];
}
BOOL AresStartupMaySwitch(BOOL defaultSelected,BOOL noModal,BOOL atRoot,BOOL distinctTarget,BOOL nativeAllows){
    return defaultSelected && noModal && atRoot && distinctTarget && nativeAllows;
}

NSArray<NSString *> *AresOrderedVisibleTabIDs(NSArray *source,NSArray *order,NSSet *hidden,NSString *selected){
    if(![source isKindOfClass:NSArray.class] || ![order isKindOfClass:NSArray.class] ||
       ![hidden isKindOfClass:NSSet.class] || source.count<1 || source.count>12 ||
       order.count!=source.count || !AresTabIdentifier(selected))return nil;
    NSMutableDictionary<NSString *,NSNumber *> *indices=[NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *ids=[NSMutableArray array];
    for(id item in source){
        NSString *identifier=AresTabIdentifier(item);
        if(!identifier || indices[identifier])return nil;
        indices[identifier]=@(ids.count);[ids addObject:identifier];
    }
    NSNumber *selectedIndex=indices[selected];if(!selectedIndex)return nil;
    uint32_t mask=0;unsigned perm[12],out[12];
    for(id item in hidden){
        NSString *identifier=AresTabIdentifier(item);NSNumber *n=identifier?indices[identifier]:nil;
        if(!n)return nil;mask|=1u<<n.unsignedIntValue;
    }
    for(NSUInteger i=0;i<order.count;i++){
        NSString *identifier=AresTabIdentifier(order[i]);NSNumber *n=identifier?indices[identifier]:nil;
        if(!n)return nil;perm[i]=n.unsignedIntValue;
    }
    size_t count=AresProjectTabOrder((unsigned)ids.count,perm,mask,selectedIndex.unsignedIntValue,out);
    if(!count)return nil;
    NSMutableArray *result=[NSMutableArray arrayWithCapacity:count];
    for(size_t i=0;i<count;i++)[result addObject:ids[out[i]]];
    return [result copy];
}
NSArray<NSString *> *AresVisibleTabIDs(NSArray *source,NSSet *hidden,NSString *selected){
    return AresOrderedVisibleTabIDs(source,source,hidden,selected);
}
