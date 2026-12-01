#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
static NSString *const Controls=@"_TtC8EDFalcon26MediaBrowserPlayerControls";
static IMP layoutReplacement,playPauseIMP;
static BOOL enabled,quarantined;
static char recognizerKey;
static NSHashTable<UIView *> *views;
AresStatus AresPlayerGestureStatus(void){
    if(quarantined)return ARES_QUARANTINED;
    Method layout=NULL,action=NULL;
    AresStatus s=AresOwnMethod(Controls,@"layoutSubviews",@"v16@0:8",UIView.class,&layout);
    if(s!=ARES_READY)return s;
    s=AresOwnMethod(Controls,@"handlePlayPauseButton",@"v16@0:8",UIView.class,&action);
    if(s!=ARES_READY)return s;
    if(layoutReplacement && method_getImplementation(layout)!=layoutReplacement)return ARES_QUARANTINED;
    if(playPauseIMP && method_getImplementation(action)!=playPauseIMP)return ARES_QUARANTINED;
    return ARES_READY;
}
BOOL AresPlayerGestureEnabled(void){return enabled && AresPlayerGestureStatus()==ARES_READY;}
static void Remove(UIView *v){
    UIGestureRecognizer *g=objc_getAssociatedObject(v,&recognizerKey);
    if(g){[v removeGestureRecognizer:g];objc_setAssociatedObject(v,&recognizerKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);}
    [views removeObject:v];
}
static void RemoveAll(void){for(UIView *v in views.allObjects)Remove(v);}
@interface AresPlayerTapTarget:NSObject<UIGestureRecognizerDelegate>
- (void)tap:(UITapGestureRecognizer *)g;
@end
@implementation AresPlayerTapTarget
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldReceiveTouch:(UITouch *)touch{
    for(UIView *v=touch.view;v && v!=g.view;v=v.superview)if([v isKindOfClass:UIControl.class])return NO;
    return AresPlayerGestureEnabled();
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other{return YES;}
- (void)tap:(UITapGestureRecognizer *)g{
    if(g.state!=UIGestureRecognizerStateRecognized || !g.view.window || g.view.hidden || g.view.alpha<0.01)return;
    if(!enabled)return;
    if(!AresPlayerGestureEnabled()){enabled=NO;quarantined=YES;RemoveAll();return;}
    if(UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    // Invoke the existing visible player's native play/pause action. No media access changes.
    ((void(*)(id,SEL))playPauseIMP)(g.view,NSSelectorFromString(@"handlePlayPauseButton"));
}
@end
static void Attach(UIView *v){
    if(!NSThread.isMainThread)return;
    if(!AresPlayerGestureEnabled()){Remove(v);return;}
    if(objc_getAssociatedObject(v,&recognizerKey))return;
    static AresPlayerTapTarget *target;static dispatch_once_t once;
    dispatch_once(&once,^{target=[AresPlayerTapTarget new];views=[NSHashTable weakObjectsHashTable];});
    UITapGestureRecognizer *g=[[UITapGestureRecognizer alloc] initWithTarget:target action:@selector(tap:)];
    g.numberOfTouchesRequired=2;g.numberOfTapsRequired=1;g.cancelsTouchesInView=NO;g.delegate=target;
    [v addGestureRecognizer:g];objc_setAssociatedObject(v,&recognizerKey,g,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[views addObject:v];
}
AresState AresRequestPlayerGesture(BOOL on){
    if(!on){enabled=NO;RemoveAll();return AresRequest(AresPlayerGestureStatus(),false);}
    AresStatus s=AresPlayerGestureStatus();if(s!=ARES_READY)return AresRequest(s,true);
    if(!layoutReplacement){
        Method layout=NULL,action=NULL;
        s=AresOwnMethod(Controls,@"layoutSubviews",@"v16@0:8",UIView.class,&layout);if(s!=ARES_READY)return AresRequest(s,true);
        s=AresOwnMethod(Controls,@"handlePlayPauseButton",@"v16@0:8",UIView.class,&action);if(s!=ARES_READY)return AresRequest(s,true);
        IMP original=method_getImplementation(layout);SEL selector=method_getName(layout);
        if(!original || !method_getImplementation(action))return AresRequest(ARES_INIT_FAILED,true);
        IMP replacement=imp_implementationWithBlock(^void(UIView *v){((void(*)(id,SEL))original)(v,selector);Attach(v);});
        if(!replacement)return AresRequest(ARES_INIT_FAILED,true);
        if(!AresInstallIMP(layout,original,replacement)){imp_removeBlock(replacement);quarantined=YES;return AresRequest(ARES_QUARANTINED,true);}
        layoutReplacement=replacement;playPauseIMP=method_getImplementation(action);
    }
    enabled=YES;return AresRequest(ARES_READY,true);
}
