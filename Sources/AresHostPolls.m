#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#include <math.h>

static NSString *const Attachment=@"OVPollAttachmentView";
static NSString *const AnswersView=@"OVAttachmentPollAnswersView";
static NSString *const Poll=@"VKPoll";
static NSString *const Answer=@"VKPollAnswer";
static NSString *const Cedar=@"KUCedar.framework/KUCedar";
static NSString *const CedarUUID=@"f98257a747f335d584bf1b90c447cb59";
static IMP installed;
static BOOL enabled;
static char bindingKey;
static NSHashTable<UIView *> *boundViews;

static BOOL Exact(id object, NSString *name){
    return object && object_getClass(object)==NSClassFromString(name);
}

static Method Own(NSString *owner,NSString *selector,NSString *encoding){
    Method method=NULL;
    if(AresOwnMethod(owner,selector,encoding,NSObject.class,&method)!=ARES_READY)return NULL;
    return method;
}

static id ObjectValue(id object,NSString *owner,NSString *selector){
    if(!Exact(object,owner))return nil;
    Method method=Own(owner,selector,@"@16@0:8");
    return method?((id(*)(id,SEL))method_getImplementation(method))(object,method_getName(method)):nil;
}

static BOOL Flag(id object,NSString *owner,NSString *selector){
    if(!Exact(object,owner))return NO;
    Method method=Own(owner,selector,@"B16@0:8");
    return method && ((BOOL(*)(id,SEL))method_getImplementation(method))(object,method_getName(method));
}

static AresStatus Probe(Method *update){
    Method method=NULL;
    AresStatus status=AresOwnMethod(Attachment,@"updateWithPoll:",@"v24@0:8@16",UIView.class,&method);
    if(status!=ARES_READY)return status;
    if(installed && method_getImplementation(method)!=installed)return ARES_QUARANTINED;
    Class answers=NSClassFromString(AnswersView);
    if(![answers isSubclassOfClass:UIView.class])return ARES_CLASS_MISSING;
    for(NSString *name in @[Poll,Answer]){
        if(!AresVerifiedClassImage(NSClassFromString(name),Cedar,CedarUUID))return ARES_HOST_CHANGED;
    }
    for(NSString *selector in @[@"loaded",@"closed",@"anonymous"]){
        if(!Own(Poll,selector,@"B16@0:8"))return ARES_METHOD_MISSING;
    }
    if(!Own(Poll,@"answers",@"@16@0:8") || !Own(Answer,@"text",@"@16@0:8") ||
       !Own(Answer,@"rate",@"f16@0:8"))return ARES_METHOD_MISSING;
    if(update)*update=method;
    return ARES_READY;
}

AresStatus AresPollResultsStatus(void){return Probe(NULL);}
BOOL AresPollResultsEnabled(void){return enabled && AresPollResultsStatus()==ARES_READY;}

static NSArray<UIView *> *VisibleSubviews(UIView *root,NSUInteger limit){
    if(!root.window || root.hidden || root.alpha<=0.01)return @[];
    NSMutableArray<UIView *> *views=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<views.count;i++){
        for(UIView *child in views[i].subviews){
            if(child.hidden || child.alpha<=0.01 || child.window!=root.window)continue;
            if(views.count>=limit)return @[];
            [views addObject:child];
        }
    }
    return views;
}

static NSString *MatchPublishedRate(NSArray<UIView *> *views,NSSet<NSString *> *answerTexts,NSString *answer,float rate){
    UILabel *label=nil;
    for(UIView *view in views){
        if(![view isKindOfClass:UILabel.class] || ![((UILabel *)view).text isEqualToString:answer])continue;
        if(label)return nil;
        label=(UILabel *)view;
    }
    if(!label || ![views containsObject:label.superview] || label.superview==views.firstObject)return nil;
    NSString *found=nil;
    for(UIView *view in VisibleSubviews(label.superview,24)){
        if(![view isKindOfClass:UILabel.class] || view==label)continue;
        if([answerTexts containsObject:((UILabel *)view).text?:@""])return nil;
        NSString *text=[((UILabel *)view).text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if(text.length<2 || text.length>10 || ![text hasSuffix:@"%"])continue;
        NSString *number=[[text substringToIndex:text.length-1] stringByReplacingOccurrencesOfString:@"," withString:@"."];
        NSScanner *scanner=[NSScanner scannerWithString:number];
        double displayed=0;
        if(![scanner scanDouble:&displayed] || !scanner.isAtEnd || !isfinite(displayed) ||
           displayed<0 || displayed>100 || fabs(displayed-rate)>0.51)continue;
        if(found)return nil;
        found=text;
    }
    return found;
}

static NSString *PublishedResults(UIView *view,id model){
    if(!AresPollResultsEnabled() || !Exact(view,Attachment) ||
       !Flag(model,Poll,@"loaded") || !Flag(model,Poll,@"closed") || Flag(model,Poll,@"anonymous"))return nil;
    NSArray *answers=ObjectValue(model,Poll,@"answers");
    if(![answers isKindOfClass:NSArray.class] || answers.count<2 || answers.count>10)return nil;
    UIView *answersView=nil;
    for(UIView *candidate in VisibleSubviews(view,96)){
        if(!Exact(candidate,AnswersView))continue;
        if(answersView)return nil;
        answersView=candidate;
    }
    if(!answersView)return nil;
    NSArray<UIView *> *labels=VisibleSubviews(answersView,80);
    Method rateMethod=Own(Answer,@"rate",@"f16@0:8");
    if(!rateMethod)return nil;
    NSMutableArray<NSString *> *results=[NSMutableArray arrayWithCapacity:answers.count];
    NSMutableOrderedSet<NSString *> *texts=[NSMutableOrderedSet orderedSetWithCapacity:answers.count];
    for(id item in answers){
        NSString *text=ObjectValue(item,Answer,@"text");
        if(![text isKindOfClass:NSString.class] || !text.length || text.length>128 || [texts containsObject:text])return nil;
        [texts addObject:text];
    }
    NSSet<NSString *> *answerTexts=texts.set;
    for(NSUInteger i=0;i<answers.count;i++){
        id item=answers[i];
        NSString *text=texts[i];
        float rate=((float(*)(id,SEL))method_getImplementation(rateMethod))(item,method_getName(rateMethod));
        if(!isfinite(rate) || rate<0 || rate>100)return nil;
        NSString *published=MatchPublishedRate(labels,answerTexts,text,rate);
        if(!published)return nil;
        [results addObject:[NSString stringWithFormat:@"%@ — %@",text,published]];
    }
    return [results componentsJoinedByString:@"\n"];
}

@interface AresPollBinding : NSObject <UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UIView *view;
@property(nonatomic,weak) id model;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@end

@implementation AresPollBinding
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction
                         configurationForMenuAtLocation:(CGPoint)location {
    if(interaction!=self.interaction || !PublishedResults(self.view,self.model))return nil;
    for(UIView *view=self.view;view;view=view.superview){
        for(id native in view.interactions){
            if(native!=interaction && [native isKindOfClass:UIContextMenuInteraction.class])return nil;
        }
    }
    __weak AresPollBinding *weak=self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        UIAction *action=[UIAction actionWithTitle:@"Результаты опроса" image:[UIImage systemImageNamed:@"chart.bar"] identifier:@"AresVK.PublishedPollResults"
            handler:^(UIAction *selected){
                dispatch_async(dispatch_get_main_queue(),^{
                    AresPollBinding *binding=weak;
                    UIView *view=binding.view;
                    if(!view || objc_getAssociatedObject(view,&bindingKey)!=binding)return;
                    NSString *result=PublishedResults(view,binding.model);
                    UIViewController *presenter=AresVisiblePresenter();
                    if(!result || !presenter || presenter.presentedViewController || presenter.transitionCoordinator ||
                       ![view isDescendantOfView:presenter.viewIfLoaded])return;
                    UIAlertController *sheet=[UIAlertController alertControllerWithTitle:@"Результаты опроса" message:result preferredStyle:UIAlertControllerStyleAlert];
                    [sheet addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];
                    [presenter presentViewController:sheet animated:YES completion:nil];
                });
            }];
        return [UIMenu menuWithTitle:@"" children:[(suggested?:@[]) arrayByAddingObject:action]];
    }];
}
@end

static void Remove(UIView *view){
    AresPollBinding *binding=objc_getAssociatedObject(view,&bindingKey);
    if(!binding)return;
    [view removeInteraction:binding.interaction];
    objc_setAssociatedObject(view,&bindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [boundViews removeObject:view];
}

AresState AresRequestPollResults(BOOL requested){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,requested);
    Method update=NULL;
    AresStatus status=Probe(&update);
    if(!requested || status!=ARES_READY){
        enabled=NO;
        for(UIView *view in boundViews.allObjects)Remove(view);
        return AresRequest(status,NO);
    }
    if(!installed){
        IMP original=method_getImplementation(update);
        if(!original)return AresRequest(ARES_INIT_FAILED,NO);
        SEL selector=method_getName(update);
        IMP hook=imp_implementationWithBlock(^void(UIView *view,id poll){
            ((void(*)(id,SEL,id))original)(view,selector,poll);
            if(!NSThread.isMainThread || !enabled || !Exact(view,Attachment))return;
            BOOL eligible=Flag(poll,Poll,@"loaded") && Flag(poll,Poll,@"closed") && !Flag(poll,Poll,@"anonymous");
            AresPollBinding *current=objc_getAssociatedObject(view,&bindingKey);
            if(eligible && current.model==poll)return;
            Remove(view);
            if(!eligible)return;
            for(id interaction in view.interactions)if([interaction isKindOfClass:UIContextMenuInteraction.class])return;
            AresPollBinding *binding=[AresPollBinding new];
            binding.view=view;
            binding.model=poll;
            binding.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:binding];
            objc_setAssociatedObject(view,&bindingKey,binding,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            [view addInteraction:binding.interaction];
            [boundViews addObject:view];
        });
        if(!hook)return AresRequest(ARES_INIT_FAILED,NO);
        if(!AresInstallIMP(update,original,hook)){
            imp_removeBlock(hook);
            return AresRequest(ARES_QUARANTINED,NO);
        }
        installed=hook;
        boundViews=[NSHashTable weakObjectsHashTable];
    }
    enabled=YES;
    return AresRequest(ARES_READY,YES);
}
