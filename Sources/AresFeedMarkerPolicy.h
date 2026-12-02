#ifndef ARES_FEED_MARKER_POLICY_H
#define ARES_FEED_MARKER_POLICY_H
#include "AresFeedPolicy.h"
// Only these two recommendation types have a native parser provenance marker.
static inline uint32_t AresFeedValidParserMask(uint32_t mask){
    return mask==ARES_FEED_FRIENDS || mask==ARES_FEED_MINIAPPS ? mask : 0;
}
// Multiple observations of a reused object in the same generation must agree.
// Zero is an explicit unknown/ambiguous observation and stays unknown.
static inline uint32_t AresFeedMergeParserMask(uint32_t previous,bool sameGeneration,uint32_t observed){
    observed=AresFeedValidParserMask(observed);
    if(!sameGeneration)return observed;
    return previous==observed?observed:0;
}
static inline uint32_t AresFeedCurrentParserMask(uint32_t marker,uint64_t markedGeneration,uint64_t currentGeneration){
    if((currentGeneration&1u) || markedGeneration!=currentGeneration)return 0;
    return AresFeedValidParserMask(marker);
}
#endif
