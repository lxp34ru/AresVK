#import "AresFeedProjection.h"
#import "AresFeedPolicy.h"
#import <objc/runtime.h>
NSArray *AresProjectFeedPage(NSArray *source,Class exactWrapper,uint32_t enabledMask,uint32_t (^classify)(id item)){
    if(![source isKindOfClass:NSArray.class] || !exactWrapper || !enabledMask || !classify ||
       source.count<2 || source.count>2048)return source;
    NSMutableArray *kept=[NSMutableArray arrayWithCapacity:source.count];
    for(id item in source){
        if(object_getClass(item)!=exactWrapper)return source;
        if(!(classify(item)&enabledMask))[kept addObject:item];
    }
    if(!AresFeedCanFilter(source.count,source.count-kept.count,true))return source;
    return [source isKindOfClass:NSMutableArray.class]?kept:[kept copy];
}
