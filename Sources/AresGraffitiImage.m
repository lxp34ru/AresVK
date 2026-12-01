#import "AresGraffitiImage.h"
#import "AresCore.h"
#include <math.h>
UIImage *AresCompactGraffitiImage(UIImage *image){
    if(!NSThread.isMainThread || ![image isKindOfClass:UIImage.class] || !image.CGImage || image.images.count)return image;
    // UIImage drawing applies orientation; use its displayed pixel dimensions.
    double pw=image.size.width*image.scale,ph=image.size.height*image.scale;
    if(!isfinite(pw)||!isfinite(ph)||pw<1||ph<1||pw>4096||ph>4096)return image;
    unsigned w=0,h=0;
    if(!AresGraffitiResizePlan((unsigned)llround(pw),(unsigned)llround(ph),&w,&h))return image;
    UIGraphicsImageRendererFormat *format=[UIGraphicsImageRendererFormat defaultFormat];
    format.scale=1;format.opaque=NO;format.preferredRange=UIGraphicsImageRendererFormatRangeStandard;
    UIGraphicsImageRenderer *renderer=[[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(w,h) format:format];
    UIImage *result=[renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx){
        CGContextSetInterpolationQuality(ctx.CGContext,kCGInterpolationHigh);
        [image drawInRect:CGRectMake(0,0,w,h)];
    }];
    if(!result.CGImage || CGImageGetWidth(result.CGImage)!=w || CGImageGetHeight(result.CGImage)!=h)return image;
    return result;
}
