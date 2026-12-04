#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresGraffitiImage.h"
#import "AresLocalImage.h"
#import <PhotosUI/PhotosUI.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#include <stdatomic.h>

static NSString *const Preview=@"VKAPLegoGraffitiPreviewController";
typedef id (*AresGraffitiInitIMP)(id __attribute__((ns_consumed)),SEL,id,id) __attribute__((ns_returns_retained));
static AresGraffitiInitIMP original;
static Class exact;
static atomic_bool enabled,quarantine;
static BOOL galleryEnabled;
static IMP galleryInstalled;
static char galleryKey,galleryPickerKey;
static NSHashTable<UIViewController *> *galleryPreviews;

@interface AresGraffitiGallery : NSObject <PHPickerViewControllerDelegate>
@property(nonatomic,weak) UIViewController *preview;
@property(nonatomic,copy) id onSendImage;
@property(nonatomic,strong) UIBarButtonItem *button;
@property(nonatomic,weak) PHPickerViewController *picker;
@property(nonatomic) BOOL loading;
- (void)open:(id)sender;
@end
static void AttachGallery(UIViewController *preview);
static AresStatus Check(Method *out);
static AresStatus GalleryStatus(Method *out);

static id CompactInit(id object __attribute__((ns_consumed)),SEL selector,id image,id callback) __attribute__((ns_returns_retained));
static id CompactInit(id object __attribute__((ns_consumed)),SEL selector,id image,id callback){
    BOOL compatible=NSThread.isMainThread && object_getClass(object)==exact && [image isKindOfClass:UIImage.class] && callback;
    if(compatible && atomic_load(&enabled))
        image=AresCompactGraffitiImage(image);
    // Keep the original callback object, native initializer semantics and send action.
    id result=original(object,selector,image,callback);
    if(compatible && galleryEnabled && object_getClass(result)==exact){
        AresGraffitiGallery *gallery=[AresGraffitiGallery new];
        gallery.preview=result;
        gallery.onSendImage=callback;
        objc_setAssociatedObject(result,&galleryKey,gallery,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [galleryPreviews addObject:result];
        if([result isViewLoaded])AttachGallery(result);
    }
    return result;
}
static AresStatus Check(Method *out){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(atomic_load(&quarantine))return ARES_QUARANTINED;
    Method m=NULL;AresStatus s=AresOwnMethod(Preview,@"initWithImage:onSend:",@"@32@0:8@16@?24",UIViewController.class,&m);
    if(s!=ARES_READY)return s;
    Class cls=objc_lookUpClass(Preview.UTF8String);
    const char *path=cls?class_getImageName(cls):NULL;
    NSString *image=path?[NSString stringWithUTF8String:path]:nil;
    if(!image || ![image.stringByResolvingSymlinksInPath isEqualToString:NSBundle.mainBundle.executablePath.stringByResolvingSymlinksInPath])return ARES_HOST_CHANGED;
    if(original && method_getImplementation(m)!=(IMP)CompactInit)return ARES_QUARANTINED;
    if(out)*out=m;
    return ARES_READY;
}
AresStatus AresGraffitiStatus(void){return Check(NULL);}
BOOL AresGraffitiEnabled(void){return atomic_load(&enabled) && Check(NULL)==ARES_READY;}
static AresStatus InstallPreview(void){
    Method m=NULL;AresStatus s=Check(&m);if(s!=ARES_READY)return s;
    if(!original){
        IMP previous=method_getImplementation(m);exact=objc_lookUpClass(Preview.UTF8String);
        if(!previous || !exact)return ARES_INIT_FAILED;
        original=(AresGraffitiInitIMP)previous;
        if(!AresInstallIMP(m,previous,(IMP)CompactInit)){
            atomic_store(&quarantine,true);return ARES_QUARANTINED;
        }
    }
    return ARES_READY;
}
AresState AresRequestGraffiti(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){atomic_store(&enabled,false);return AresRequest(Check(NULL),false);}
    AresStatus s=InstallPreview();if(s!=ARES_READY)return AresRequest(s,true);
    atomic_store(&enabled,true);return AresRequest(ARES_READY,true);
}

static BOOL CanChooseImage(UIViewController *preview,AresGraffitiGallery *gallery){
    UIWindow *window=preview.viewIfLoaded.window;
    UINavigationController *nav=preview.navigationController;
    return galleryEnabled && AresVerifiedHost() && object_getClass(preview)==exact &&
        objc_getAssociatedObject(preview,&galleryKey)==gallery && window.isKeyWindow &&
        window.windowScene.activationState==UISceneActivationStateForegroundActive &&
        nav.topViewController==preview && !nav.navigationBarHidden && !preview.presentedViewController &&
        !preview.isBeingDismissed && !preview.transitionCoordinator;
}

@implementation AresGraffitiGallery
- (void)open:(id)sender{
    UIViewController *preview=self.preview;
    if(sender!=self.button || self.loading || self.picker || !CanChooseImage(preview,self) ||
       ![preview.navigationItem.rightBarButtonItems containsObject:self.button])return;
    PHPickerConfiguration *configuration=[PHPickerConfiguration new];
    configuration.filter=[PHPickerFilter imagesFilter];
    configuration.selectionLimit=1;
    configuration.preferredAssetRepresentationMode=PHPickerConfigurationAssetRepresentationModeCurrent;
    PHPickerViewController *picker=[[PHPickerViewController alloc] initWithConfiguration:configuration];
    self.picker=picker;picker.delegate=self;
    objc_setAssociatedObject(picker,&galleryPickerKey,self,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [preview presentViewController:picker animated:YES completion:nil];
}
- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results{
    if(picker!=self.picker)return;
    self.picker=nil;
    // Keep the original preview and send block available until the selection returns.
    [picker dismissViewControllerAnimated:YES completion:^{
        objc_setAssociatedObject(picker,&galleryPickerKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UIViewController *owner=self.preview;
        if(results.count!=1 || !galleryEnabled || !owner || objc_getAssociatedObject(owner,&galleryKey)!=self)return;
        NSItemProvider *provider=results.firstObject.itemProvider;
        NSString *identifier=nil;
        for(NSString *candidate in provider.registeredTypeIdentifiers){
            if([[UTType typeWithIdentifier:candidate] conformsToType:UTTypeImage]){identifier=candidate;break;}
        }
        if(!identifier.length)return;
        self.loading=YES;
        [provider loadFileRepresentationForTypeIdentifier:identifier completionHandler:^(NSURL *url,NSError *error){
            NSData *png=(!error && url)?AresReadLocalPNG(url,1024,5*1024*1024):nil;
            dispatch_async(dispatch_get_main_queue(),^{
                self.loading=NO;
                UIViewController *preview=self.preview;
                if(!CanChooseImage(preview,self) || GalleryStatus(NULL)!=ARES_READY)return;
                UIImage *image=png?[UIImage imageWithData:png]:nil;
                if(!image){
                    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Отправка граффити" message:@"Не удалось подготовить выбранное изображение." preferredStyle:UIAlertControllerStyleAlert];
                    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]];
                    [preview presentViewController:a animated:YES completion:nil];
                    return;
                }
                Method method=NULL;
                id callback=self.onSendImage;
                if(!callback || Check(&method)!=ARES_READY)return;
                AresGraffitiInitIMP constructor=(AresGraffitiInitIMP)method_getImplementation(method);
                UIViewController *replacement=constructor([exact alloc],method_getName(method),image,callback);
                UINavigationController *nav=preview.navigationController;
                if(object_getClass(replacement)!=exact || !CanChooseImage(preview,self) || nav.viewControllers.lastObject!=preview)return;
                NSMutableArray<UIViewController *> *stack=[nav.viewControllers mutableCopy];
                [stack replaceObjectAtIndex:stack.count-1 withObject:replacement];
                [nav setViewControllers:stack animated:NO];
            });
        }];
    }];
}
@end

static void AttachGallery(UIViewController *preview){
    if(!galleryEnabled || object_getClass(preview)!=exact)return;
    AresGraffitiGallery *gallery=objc_getAssociatedObject(preview,&galleryKey);
    if(!gallery || gallery.button)return;
    gallery.button=[[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"photo.on.rectangle"]
        style:UIBarButtonItemStylePlain target:gallery action:@selector(open:)];
    gallery.button.accessibilityLabel=@"Выбрать изображение для граффити";
    NSArray *items=preview.navigationItem.rightBarButtonItems?:@[];
    preview.navigationItem.rightBarButtonItems=[items arrayByAddingObject:gallery.button];
}
static AresStatus GalleryStatus(Method *out){
    AresStatus status=Check(NULL);if(status!=ARES_READY)return status;
    Method m=NULL;
    status=AresOwnMethod(Preview,@"viewDidLoad",@"v16@0:8",UIViewController.class,&m);
    if(status!=ARES_READY)return status;
    if(galleryInstalled && method_getImplementation(m)!=galleryInstalled)return ARES_QUARANTINED;
    if(out)*out=m;
    return ARES_READY;
}
AresStatus AresSendGraffitiStatus(void){return GalleryStatus(NULL);}
BOOL AresSendGraffitiEnabled(void){return galleryEnabled && AresSendGraffitiStatus()==ARES_READY;}
AresState AresRequestSendGraffiti(BOOL requested){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,requested);
    Method viewLoad=NULL;AresStatus status=GalleryStatus(&viewLoad);
    if(!requested || status!=ARES_READY){
        galleryEnabled=NO;
        for(UIViewController *preview in galleryPreviews.allObjects){
            AresGraffitiGallery *gallery=objc_getAssociatedObject(preview,&galleryKey);
            NSMutableArray *items=[preview.navigationItem.rightBarButtonItems mutableCopy];
            if(gallery.button && [items containsObject:gallery.button]){
                [items removeObjectIdenticalTo:gallery.button];
                preview.navigationItem.rightBarButtonItems=items;
            }
            objc_setAssociatedObject(preview,&galleryKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [galleryPreviews removeAllObjects];
        return AresRequest(status,NO);
    }
    status=InstallPreview();
    if(status!=ARES_READY)return AresRequest(status,NO);
    if(!galleryInstalled){
        IMP native=method_getImplementation(viewLoad);
        if(!native)return AresRequest(ARES_INIT_FAILED,NO);
        SEL selector=method_getName(viewLoad);
        IMP hook=imp_implementationWithBlock(^void(UIViewController *preview){
            ((void(*)(id,SEL))native)(preview,selector);
            if(NSThread.isMainThread)AttachGallery(preview);
        });
        if(!hook)return AresRequest(ARES_INIT_FAILED,NO);
        if(!AresInstallIMP(viewLoad,native,hook)){
            imp_removeBlock(hook);return AresRequest(ARES_QUARANTINED,NO);
        }
        galleryInstalled=hook;
        galleryPreviews=[NSHashTable weakObjectsHashTable];
    }
    galleryEnabled=YES;
    return AresRequest(ARES_READY,YES);
}
