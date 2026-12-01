#include "AresFeedPolicy.h"
#include <string.h>
uint32_t AresFeedClassMask(const char *name){
    if(!name)return 0;
    if(!strcmp(name,"VKFeedFriends"))return ARES_FEED_FRIENDS;
    if(!strcmp(name,"VKFeedAds") || !strcmp(name,"_TtC7KUCedar14VKFeedAdsBlock"))return ARES_FEED_ADS;
    if(!strcmp(name,"_TtC7KUCedar14FeedClipsBlock"))return ARES_FEED_CLIPS;
    if(!strcmp(name,"_TtC7KUCedar26FeedVideosRecommendedBlock"))return ARES_FEED_VIDEOS;
    // A single clip, ordinary post, generic web-app or unknown model is not a recommendation.
    return 0;
}
bool AresFeedCanFilter(size_t originalCount,size_t removedCount,bool allWrappersVerified){
    return allWrappersVerified && originalCount>1 && originalCount<=2048 && removedCount>0 && removedCount<originalCount;
}

bool AresCreatorHeaderMatches(const char *title){
    return title && (!strcmp(title,"Авторы для вас") || !strcmp(title,"Creators for You"));
}
