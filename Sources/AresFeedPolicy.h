#ifndef ARES_FEED_POLICY_H
#define ARES_FEED_POLICY_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
enum { ARES_FEED_FRIENDS=1u, ARES_FEED_MINIAPPS=2u, ARES_FEED_CLIPS=4u, ARES_FEED_VIDEOS=8u, ARES_FEED_ADS=16u };
uint32_t AresFeedClassMask(const char *exactClass);
bool AresFeedCanFilter(size_t originalCount,size_t removedCount,bool allWrappersVerified);
// A filtered result is committed only if its policy generation and enabled
// mask stayed unchanged and all relevant hook/getter ownership is intact.
bool AresFeedSnapshotValid(uint32_t initialMask,uint32_t currentMask,uint64_t initialGeneration,uint64_t currentGeneration,bool ownershipIntact);
bool AresCreatorHeaderMatches(const char *title);
#endif
