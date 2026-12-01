#import "AresMethodPolicy.h"
#include <string.h>
AresStatus AresFindOwnMethod(Class cls, SEL sel, const char *encoding, Class base, Method *out){
    if(out)*out=NULL;
    if(!cls)return ARES_CLASS_MISSING;
    if(!sel || !encoding || !*encoding || !base)return ARES_INIT_FAILED;
    BOOL matches=NO;
    for(Class c=cls;c;c=class_getSuperclass(c))if(c==base){matches=YES;break;}
    if(!matches)return ARES_ABI_CHANGED;
    // The runtime's method identity, not IMP identity, distinguishes an own override
    // from an inherited method. Equal IMPs can legitimately implement distinct methods.
    Method m=class_getInstanceMethod(cls,sel);
    if(!m)return ARES_METHOD_MISSING;
    Class parent=class_getSuperclass(cls);
    if(parent && m==class_getInstanceMethod(parent,sel))return ARES_METHOD_MISSING;
    const char *actual=method_getTypeEncoding(m);
    if(!actual || strcmp(actual,encoding))return ARES_ABI_CHANGED;
    if(out)*out=m;
    return ARES_READY;
}
