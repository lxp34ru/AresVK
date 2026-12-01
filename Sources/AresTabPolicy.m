#import "AresTabPolicy.h"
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

NSArray<NSString *> *AresVisibleTabIDs(NSArray *source,NSSet *hidden,NSString *selected){
    if(![source isKindOfClass:NSArray.class] || ![hidden isKindOfClass:NSSet.class] ||
       source.count<1 || source.count>12 || !AresTabIdentifier(selected))return nil;
    NSMutableSet *seen=[NSMutableSet set];
    NSMutableArray *out=[NSMutableArray array];
    for(id item in source){
        NSString *identifier=AresTabIdentifier(item);
        if(!identifier || [seen containsObject:identifier])return nil;
        [seen addObject:identifier];
        if(![hidden containsObject:identifier])[out addObject:identifier];
    }
    if(![hidden isSubsetOfSet:seen] || ![seen containsObject:selected] ||
       [hidden containsObject:selected] || !out.count || out.count>6)return nil;
    return [out copy];
}
