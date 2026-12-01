#import "AresMethodPolicy.h"
#include <string.h>
#include <stdlib.h>
AresStatus AresFindOwnMethod(Class cls, SEL sel, const char *encoding, Class base, Method *out){
    if(out)*out=NULL;
    if(!cls)return ARES_CLASS_MISSING;
    if(!sel || !encoding || !*encoding || !base)return ARES_INIT_FAILED;
    BOOL matches=NO;
    for(Class c=cls;c;c=class_getSuperclass(c))if(c==base){matches=YES;break;}
    if(!matches)return ARES_ABI_CHANGED;
    // Cache successful own-method discoveries only. A missing selector is not
    // looked up through class_getInstanceMethod, which may trigger method resolution.
    static NSCache<NSString *,NSValue *> *cache;static dispatch_once_t once;
    dispatch_once(&once,^{cache=[NSCache new];cache.countLimit=512;});
    NSString *key=[NSString stringWithFormat:@"%p:%p",(__bridge void *)cls,(void *)sel];
    Method m=(Method)[cache objectForKey:key].pointerValue;
    if(m && m!=class_getInstanceMethod(cls,sel)){[cache removeObjectForKey:key];m=NULL;}
    if(!m){
        unsigned count=0;Method *list=class_copyMethodList(cls,&count);
        for(unsigned i=0;i<count;i++)if(method_getName(list[i])==sel){m=list[i];break;}
        free(list);
        if(!m)return ARES_METHOD_MISSING;
        [cache setObject:[NSValue valueWithPointer:m] forKey:key];
    }
    const char *actual=method_getTypeEncoding(m);
    if(!actual || strcmp(actual,encoding))return ARES_ABI_CHANGED;
    if(out)*out=m;
    return ARES_READY;
}
