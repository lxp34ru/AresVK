#include "AresCore.h"
AresStatus AresEvaluate(AresProbe p) {
    if (!p.allowed) return ARES_RESTRICTED;
    if (!p.implemented) return ARES_UNIMPLEMENTED;
    if (p.quarantined) return ARES_QUARANTINED;
    if (!p.host_verified) return ARES_HOST_CHANGED;
    if (!p.class_present) return ARES_CLASS_MISSING;
    if (!p.method_present) return ARES_METHOD_MISSING;
    if (!p.abi_matches) return ARES_ABI_CHANGED;
    if (!p.initialized) return ARES_INIT_FAILED;
    return ARES_READY;
}
AresState AresRequest(AresStatus s, bool requested) {
    return (AresState){s, requested && s == ARES_READY};
}
const char *AresReason(AresStatus s) {
    switch (s) {
        case ARES_READY: return "Готово";
        case ARES_UNIMPLEMENTED: return "Функция ещё не адаптирована.";
        case ARES_RESTRICTED: return "Эта возможность не поддерживается.";
        case ARES_HOST_CHANGED: return "Функция пока не поддерживает эту версию ВК.";
        case ARES_CLASS_MISSING: case ARES_METHOD_MISSING: case ARES_ABI_CHANGED: return "Функция несовместима с этой версией ВК.";
        case ARES_INIT_FAILED: return "Не удалось включить функцию.";
        case ARES_QUARANTINED: return "Функция отключена после ошибки.";
        default: return "Неизвестная ошибка совместимости.";
    }
}

bool AresSuppressTypingReport(bool enabled,bool exactClass,int64_t textLength){return enabled && exactClass && textLength>0;}

#include <math.h>
bool AresIsCompactBanner(double width,double height,double windowWidth,double windowHeight){
    if(!isfinite(width) || !isfinite(height) || !isfinite(windowWidth) || !isfinite(windowHeight))return false;
    if(width<=0 || height<=0 || windowWidth<=0 || windowHeight<=0)return false;
    return width>=windowWidth*0.2 && width<=windowWidth*1.1 && height<=windowHeight*0.4;
}

bool AresShouldRouteMusicButton(bool enabled,bool exactCallback,bool presenterReady,bool directURL){
    return enabled && exactCallback && presenterReady && directURL;
}

bool AresShouldDeferMediaExport(bool backgroundAllowed,bool appActive){return backgroundAllowed && !appActive;}

bool AresMayHideSearchTab(unsigned count,unsigned selected,unsigned candidate,bool requested,bool controlSelected){
    return count>=2 && count<=10 && selected<count && candidate<count && candidate!=selected && requested && !controlSelected;
}

#include <string.h>
bool AresSuppressPostTextTelemetry(bool enabled,bool exactClass,const char *selector){
    if(!enabled || !exactClass || !selector)return false;
    return !strcmp(selector,"didSelectText") || !strcmp(selector,"didSelectAllText") || !strcmp(selector,"didCopyText");
}

bool AresGraffitiResizePlan(unsigned width,unsigned height,unsigned *outWidth,unsigned *outHeight){
    if(outWidth)*outWidth=0;
    if(outHeight)*outHeight=0;
    if(!outWidth || !outHeight || !width || !height || width>4096 || height>4096)return false;
    unsigned longest=width>height?width:height;
    if(longest<=1024)return false;
    // Integer aspect-ratio calculation, round to closest pixel without upscaling.
    unsigned w=(width*1024u+longest/2u)/longest;
    unsigned h=(height*1024u+longest/2u)/longest;
    if(!w)w=1;
    if(!h)h=1;
    *outWidth=w;*outHeight=h;
    return true;
}
