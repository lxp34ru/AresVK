#import "AresTextPolicy.h"
#include <math.h>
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

BOOL AresPostImageSizeAllowed(double width,double height,double scale){
    if(!isfinite(width)||!isfinite(height)||!isfinite(scale)||width<1||height<1||scale<1||scale>3)return NO;
    double w=ceil(width*scale),h=ceil(height*scale);
    // At most eight megapixels, 32 MiB of raw RGBA storage.
    return w<=4096 && h<=4096 && w*h<=8000000;
}

NSString *AresRepostCopyText(id value,BOOL hasExpandFade,BOOL visible){
    if(hasExpandFade || !visible)return nil;
    // TextKit's getter may return attributed text. Preserve only actual text,
    // never attachment objects or guessed accessibility labels.
    if([value isKindOfClass:NSAttributedString.class]){
        NSAttributedString *a=value;
        if(a.length>65536)return nil;
        if([a.string rangeOfString:@"\uFFFC"].location!=NSNotFound)return nil;
        value=a.string;
    }
    return AresCopyablePostText(value,NO,visible);
}

NSString *AresTranslatablePostText(id value,BOOL visible){
    NSString *text=AresCopyablePostText(value,NO,visible);
    return text.length<=12000?text:nil;
}
NSString *AresChatTranslationText(id value,int64_t cmid,int64_t peer,BOOL visible){
    if(cmid<=0 || !peer)return nil;
    return AresTranslatablePostText(value,visible);
}
