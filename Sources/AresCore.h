#ifndef ARES_CORE_H
#define ARES_CORE_H
#include <stdbool.h>
#include <stdint.h>
typedef enum { ARES_READY, ARES_UNIMPLEMENTED, ARES_RESTRICTED, ARES_HOST_CHANGED, ARES_CLASS_MISSING, ARES_METHOD_MISSING, ARES_ABI_CHANGED, ARES_INIT_FAILED, ARES_QUARANTINED } AresStatus;
typedef struct { AresStatus status; bool enabled; } AresState;
typedef struct { bool implemented, allowed, host_verified, class_present, method_present, abi_matches, initialized, quarantined; } AresProbe;
AresStatus AresEvaluate(AresProbe p);
AresState AresRequest(AresStatus status, bool requested);
const char *AresReason(AresStatus status);
bool AresSuppressTypingReport(bool enabled,bool exactClass,int64_t textLength);
// Pure, conservative geometry guard for embedded story banners.
bool AresIsCompactBanner(double width,double height,double windowWidth,double windowHeight);
bool AresShouldRouteMusicButton(bool enabled,bool exactCallback,bool presenterReady,bool directURL);
bool AresShouldDeferMediaExport(bool backgroundAllowed,bool appActive);
bool AresMayHideSearchTab(unsigned count,unsigned selected,unsigned candidate,bool requested,bool controlSelected);
bool AresSuppressPostTextTelemetry(bool enabled,bool exactClass,const char *selector);
bool AresGraffitiResizePlan(unsigned width,unsigned height,unsigned *outWidth,unsigned *outHeight);
#endif
