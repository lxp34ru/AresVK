#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#include <math.h>

static NSString *const LoadButton=@"VKVideoLoadStatusButtonNew";
static NSString *const PlayerActions=@"VideoPlayerActionsView";
static NSString *const NativeRing=@"OG33gAYtpK4BzDPprJamokW0VRe5nU6c";
static NSString *const LoadInfo=@"VKVideoLoadStatusInfo";
static IMP installed;
static BOOL enabled;
static char progressKey;
static NSHashTable<UIView *> *owners;

@interface AresVideoProgressBinding : NSObject
@property(nonatomic,weak) UIView *ring;
@property(nonatomic,weak) id video;
@property(nonatomic,strong) UILabel *label;
@property(nonatomic,copy) NSString *ownedAccessibilityValue;
@property(nonatomic,copy) NSString *originalAccessibilityValue;
@end
@implementation AresVideoProgressBinding
@end

static BOOL Exact(id object,NSString *name){
    return object && object_getClass(object)==NSClassFromString(name);
}
static Method Own(NSString *owner,NSString *selector,NSString *encoding,Class base){
    Method method=NULL;
    return AresOwnMethod(owner,selector,encoding,base,&method)==ARES_READY?method:NULL;
}
static id Get(id object,NSString *owner,NSString *selector,Class base){
    if(!Exact(object,owner))return nil;
    Method method=Own(owner,selector,@"@16@0:8",base);
    return method?((id(*)(id,SEL))method_getImplementation(method))(object,method_getName(method)):nil;
}
static double Number(id object,NSString *owner,NSString *selector,Class base){
    if(!Exact(object,owner))return NAN;
    Method method=Own(owner,selector,@"d16@0:8",base);
    return method?((double(*)(id,SEL))method_getImplementation(method))(object,method_getName(method)):NAN;
}
static AresStatus Probe(Method *out){
    Method method=NULL;
    AresStatus status=AresOwnMethod(LoadButton,@"receiveVideoLoadStatusInfo:",@"v24@0:8@16",UIView.class,&method);
    if(status!=ARES_READY)return status;
    if(installed && method_getImplementation(method)!=installed)return ARES_QUARANTINED;
    if(!Own(LoadButton,@"progressView",@"@16@0:8",UIView.class) ||
       !Own(LoadButton,@"containedVideoObject",@"@16@0:8",UIView.class) ||
       !Own(PlayerActions,@"loadButton",@"@16@0:8",UIView.class) ||
       !Own(PlayerActions,@"loadVisibility",@"B16@0:8",UIView.class) ||
       !Own(NativeRing,@"progress",@"d16@0:8",UIView.class) ||
       !Own(LoadInfo,@"completePercent",@"d16@0:8",NSObject.class) ||
       !Own(LoadInfo,@"error",@"@16@0:8",NSObject.class))return ARES_METHOD_MISSING;
    if(out)*out=method;
    return ARES_READY;
}
AresStatus AresNativeVideoProgressStatus(void){return Probe(NULL);}
BOOL AresNativeVideoProgressEnabled(void){return enabled && AresNativeVideoProgressStatus()==ARES_READY;}

static void Clear(UIView *button){
    AresVideoProgressBinding *binding=objc_getAssociatedObject(button,&progressKey);
    if(!binding)return;
    if(binding.ownedAccessibilityValue && [button.accessibilityValue isEqualToString:binding.ownedAccessibilityValue])
        button.accessibilityValue=binding.originalAccessibilityValue;
    [binding.label removeFromSuperview];
    objc_setAssociatedObject(button,&progressKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [owners removeObject:button];
}

static BOOL CurrentLoadControl(UIView *button,UIView *ring){
    UIWindow *window=button.window;
    if(!window.isKeyWindow || window.windowScene.activationState!=UISceneActivationStateForegroundActive ||
       ring.window!=window || ![ring isDescendantOfView:button] || ring.hidden || ring.alpha<=0.01)return NO;
    for(UIView *view=button;view;view=view.superview){
        if(view.hidden || view.alpha<=0.01)return NO;
        if(!Exact(view,PlayerActions))continue;
        Method visible=Own(PlayerActions,@"loadVisibility",@"B16@0:8",UIView.class);
        return visible && ((BOOL(*)(id,SEL))method_getImplementation(visible))(view,method_getName(visible)) &&
            Get(view,PlayerActions,@"loadButton",UIView.class)==button;
    }
    return NO;
}

NSInteger AresVerifiedProgressPercent(double rendered,double reported){
    if(!isfinite(rendered) || !isfinite(reported) || rendered<=0 || rendered>1 || reported<=0 || reported>100)return NSNotFound;
    if(fabs(rendered-reported)>0.005 && fabs(rendered-reported/100.0)>0.005)return NSNotFound;
    return rendered==1.0?100:MIN(99,(NSInteger)floor(rendered*100.0+1e-6));
}

static void Update(UIView *button,id info,id video){
    UIView *ring=Get(button,LoadButton,@"progressView",UIView.class);
    if(!video || Get(button,LoadButton,@"containedVideoObject",UIView.class)!=video || !Exact(ring,NativeRing) ||
       !Exact(info,LoadInfo) || Get(info,LoadInfo,@"error",NSObject.class) || !CurrentLoadControl(button,ring)){
        Clear(button);return;
    }
    NSInteger percent=AresVerifiedProgressPercent(Number(ring,NativeRing,@"progress",UIView.class),
                                                     Number(info,LoadInfo,@"completePercent",NSObject.class));
    if(percent==NSNotFound || CGRectGetWidth(ring.bounds)<28 || CGRectGetHeight(ring.bounds)<22){
        Clear(button);return;
    }
    AresVideoProgressBinding *binding=objc_getAssociatedObject(button,&progressKey);
    if(binding && (binding.ring!=ring || binding.video!=video)){
        Clear(button);
        binding=nil;
    }
    if(!binding){
        binding=[AresVideoProgressBinding new];
        binding.ring=ring;binding.video=video;
        UILabel *label=[UILabel new];
        label.font=[UIFont monospacedDigitSystemFontOfSize:9 weight:UIFontWeightMedium];
        label.textColor=button.tintColor;
        label.textAlignment=NSTextAlignmentCenter;
        label.userInteractionEnabled=NO;
        label.translatesAutoresizingMaskIntoConstraints=NO;
        [ring addSubview:label];
        [NSLayoutConstraint activateConstraints:@[
            [label.centerXAnchor constraintEqualToAnchor:ring.centerXAnchor],
            [label.centerYAnchor constraintEqualToAnchor:ring.centerYAnchor]]];
        binding.label=label;
        objc_setAssociatedObject(button,&progressKey,binding,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [owners addObject:button];
    }
    NSString *text=[NSString stringWithFormat:@"%ld%%",(long)percent];
    if(![binding.label.text isEqualToString:text])binding.label.text=text;
    NSString *accessibilityValue=button.accessibilityValue;
    if(!accessibilityValue.length || [accessibilityValue isEqualToString:binding.ownedAccessibilityValue]){
        if(!accessibilityValue.length)binding.originalAccessibilityValue=accessibilityValue;
        if(![accessibilityValue isEqualToString:text]){
            binding.ownedAccessibilityValue=text;
            button.accessibilityValue=text;
        }
    }
}

AresState AresRequestNativeVideoProgress(BOOL requested){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,requested);
    Method event=NULL;
    AresStatus status=Probe(&event);
    if(!requested || status!=ARES_READY){
        enabled=NO;
        for(UIView *button in owners.allObjects)Clear(button);
        return AresRequest(status,NO);
    }
    if(!installed){
        IMP original=method_getImplementation(event);
        SEL selector=method_getName(event);
        if(!original)return AresRequest(ARES_INIT_FAILED,NO);
        IMP hook=imp_implementationWithBlock(^void(UIView *button,id info){
            BOOL observe=NSThread.isMainThread && enabled && Exact(button,LoadButton);
            id video=observe?Get(button,LoadButton,@"containedVideoObject",UIView.class):nil;
            ((void(*)(id,SEL,id))original)(button,selector,info);
            if(observe && enabled)Update(button,info,video);
        });
        if(!hook)return AresRequest(ARES_INIT_FAILED,NO);
        if(!AresInstallIMP(event,original,hook)){
            imp_removeBlock(hook);return AresRequest(ARES_QUARANTINED,NO);
        }
        installed=hook;
        owners=[NSHashTable weakObjectsHashTable];
    }
    enabled=YES;
    return AresRequest(ARES_READY,YES);
}
