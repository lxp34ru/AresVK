#include "AresCore.h"
#include "AresFeedPolicy.h"
#include <assert.h>
#include <stdio.h>
#include <math.h>
int main(void) {
    unsigned n=0;
    for (unsigned bits=0; bits<256; ++bits) {
        AresProbe p={bits&1,bits&2,bits&4,bits&8,bits&16,bits&32,bits&64,bits&128};
        AresStatus s=AresEvaluate(p);
        assert((s==ARES_READY)==(bits==127));
        assert(AresRequest(s,true).enabled==(bits==127));
        assert(!AresRequest(s,false).enabled);
        assert(AresReason(s)!=NULL && AresReason(s)[0]);
        n++;
    }
    AresProbe a={true,true,true,true,true,true,true,false};
    AresProbe b=a; b.abi_matches=false;
    assert(AresRequest(AresEvaluate(a),true).enabled);
    assert(!AresRequest(AresEvaluate(b),true).enabled);
    a.host_verified=false;
    assert(AresEvaluate(a)==ARES_HOST_CHANGED);
    assert(!AresRequest(AresEvaluate(a),true).enabled);
    for(int enabled=0;enabled<=1;enabled++)for(int exact=0;exact<=1;exact++){
        assert(!AresSuppressTypingReport(enabled,exact,0));
        assert(!AresSuppressTypingReport(enabled,exact,-1));
        assert(AresSuppressTypingReport(enabled,exact,1)==(enabled && exact));
        assert(AresSuppressTypingReport(enabled,exact,INT64_MAX)==(enabled && exact));
    }
    puts("PASS: typing opt-out only suppresses positive-length reports on exact route");
    assert(AresIsCompactBanner(390,100,390,844));
    assert(AresIsCompactBanner(120,100,390,844));
    assert(!AresIsCompactBanner(390,844,390,844));
    assert(!AresIsCompactBanner(390,400,390,844));
    assert(!AresIsCompactBanner(390,0,390,844));
    assert(!AresIsCompactBanner(0,100,390,844));
    assert(!AresIsCompactBanner(390,100,0,844));
    assert(!AresIsCompactBanner(NAN,100,390,844));
    assert(!AresIsCompactBanner(390,INFINITY,390,844));
    puts("PASS: compact story-banner geometry, full-screen guard and invalid values");
    for(unsigned bits=0;bits<16;bits++)
        assert(AresShouldRouteMusicButton(bits&1,bits&2,bits&4,bits&8)==(bits==15));
    puts("PASS: native music button route requires all four conditions");
    for(unsigned b=0;b<4;b++)assert(AresShouldDeferMediaExport(b&1,b&2)==(b==1));
    puts("PASS: media export defers only with explicit background allowance and inactive app");
    for(unsigned count=0;count<=12;count++)for(unsigned selected=0;selected<=12;selected++)for(unsigned candidate=0;candidate<=12;candidate++)for(unsigned flags=0;flags<4;flags++){
        bool expected=count>=2 && count<=10 && selected<count && candidate<count && candidate!=selected && flags==1;
        assert(AresMayHideSearchTab(count,selected,candidate,flags&1,flags&2)==expected);
    }
    puts("PASS: search tabs retain selected and at least one visible tab; reject invalid indices");
    assert(AresFeedClassMask("VKFeedFriends")==ARES_FEED_FRIENDS);
    assert(AresFeedClassMask("VKFeedAds")==ARES_FEED_ADS);
    assert(AresFeedClassMask("_TtC7KUCedar14FeedClipsBlock")==ARES_FEED_CLIPS);
    assert(AresFeedClassMask("_TtC7KUCedar26FeedVideosRecommendedBlock")==ARES_FEED_VIDEOS);
    assert(AresFeedClassMask("_TtC7KUCedar14VKFeedAdsBlock")==ARES_FEED_ADS);
    assert(!AresFeedClassMask("VKFeedClip"));assert(!AresFeedClassMask("VKPost"));
    assert(!AresFeedClassMask("_TtC7KUCedar16VKFeedClipsBlock"));assert(!AresFeedClassMask("VKFeedWebApp"));
    assert(!AresFeedClassMask(NULL));assert(!AresFeedClassMask("VKFeedFriendsSubclass"));
    for(size_t n=0;n<12;n++)for(size_t removed=0;removed<12;removed++)for(int verified=0;verified<2;verified++)
        assert(AresFeedCanFilter(n,removed,verified)==(verified && n>1 && removed>0 && removed<n));
    assert(!AresFeedCanFilter(2049,1,true));
    for(uint32_t first=0;first<64;first++)for(uint32_t current=0;current<64;current++)
        for(uint64_t a=0;a<4;a++)for(uint64_t b=0;b<4;b++)for(unsigned ok=0;ok<2;ok++)
            assert(AresFeedSnapshotValid(first,current,a,b,ok)==(ok && first>0 && first<32 && first==current && a==b && !(a&1)));
    puts("PASS: feed snapshot rejects stale settings, incomplete publication and hook conflict");
    puts("PASS: exact feed model classification, ordinary content retained, no empty/unknown pages");
    for(unsigned flags=0;flags<4;flags++){
        bool expected=flags==3;
        assert(AresSuppressPostTextTelemetry(flags&1,flags&2,"didSelectText")==expected);
        assert(AresSuppressPostTextTelemetry(flags&1,flags&2,"didSelectAllText")==expected);
        assert(AresSuppressPostTextTelemetry(flags&1,flags&2,"didCopyText")==expected);
        assert(!AresSuppressPostTextTelemetry(flags&1,flags&2,"didCopyText:"));
        assert(!AresSuppressPostTextTelemetry(flags&1,flags&2,"login"));
        assert(!AresSuppressPostTextTelemetry(flags&1,flags&2,NULL));
    }
    puts("PASS: exact optional post-text telemetry routes; unknown events unchanged");
    unsigned gw=0,gh=0;
    assert(AresGraffitiResizePlan(2048,1024,&gw,&gh) && gw==1024 && gh==512);
    assert(AresGraffitiResizePlan(768,2048,&gw,&gh) && gw==384 && gh==1024);
    assert(AresGraffitiResizePlan(4096,1,&gw,&gh) && gw==1024 && gh==1);
    assert(!AresGraffitiResizePlan(1024,1024,&gw,&gh) && gw==0 && gh==0);
    assert(!AresGraffitiResizePlan(4097,1024,&gw,&gh));
    assert(!AresGraffitiResizePlan(0,1024,&gw,&gh));
    for(unsigned w=1;w<=4096;w+=31)for(unsigned h=1;h<=4096;h+=37){
        if(AresGraffitiResizePlan(w,h,&gw,&gh))assert(gw && gh && gw<=w && gh<=h && (gw==1024 || gh==1024));
    }
    puts("PASS: graffiti resize geometry, no upscale and bounded inputs");
    assert(AresCreatorHeaderMatches("Авторы для вас"));
    assert(AresCreatorHeaderMatches("Creators for You"));
    assert(!AresCreatorHeaderMatches("Рекомендованные каналы"));
    assert(!AresCreatorHeaderMatches("Авторы"));
    assert(!AresCreatorHeaderMatches("Creators for You!"));
    assert(!AresCreatorHeaderMatches(NULL));
    puts("PASS: exact recommended creators header, unrelated labels unchanged");
    printf("PASS: %u probe combinations, enable/disable, module independence and update gate\n",n);
}
