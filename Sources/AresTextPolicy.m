#import "AresTextPolicy.h"
NSString *AresCopyablePostText(id value,BOOL editable,BOOL visible){
    if(editable || !visible || ![value isKindOfClass:NSString.class])return nil;
    NSString *s=value;
    if(!s.length || s.length>65536 || ![s stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length)return nil;
    if([s rangeOfString:[NSString stringWithFormat:@"%C",(unichar)0]].location!=NSNotFound)return nil;
    return [s copy];
}
BOOL AresPostTextStillMatches(NSString *snapshot,id current,BOOL editable,BOOL visible){
    NSString *value=AresCopyablePostText(current,editable,visible);
    return snapshot.length && value && [snapshot isEqualToString:value];
}
