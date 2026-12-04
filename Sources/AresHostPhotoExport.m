#import "AresHost.h"
#import "AresHostProbe.h"
#import "AresRuntime.h"
#import "AresProfilePolicy.h"
#import "AresTextPolicy.h"
#import "AresPhotoTransfer.h"
#import "AresPhotoFilePolicy.h"
#import <Photos/Photos.h>
#import <objc/runtime.h>
static NSString *const Cedar=@"KUCedar.framework/KUCedar";
static NSString *const UUID=@"f98257a747f335d584bf1b90c447cb59";
static NSString *const Photo=@"VKPhoto";
static NSString *const names[]={@"bQkveoyeIZeAxp3KFfe7rFLvAunjUf0d",@"zVcEbVQLz7y83gP8YuDueMJZ7CvICODR"};
static IMP hooks[2];
static BOOL enabled,quarantine,saving;
static char BindingKey;
static NSHashTable<UIView *> *views;
static BOOL Exact(id obj,NSString *name){return obj && object_getClass(obj)==objc_lookUpClass(name.UTF8String);}
static NSInteger Kind(id obj){for(NSInteger i=0;i<2;i++)if(Exact(obj,names[i]))return i;return -1;}
static AresStatus Check(NSInteger i,Method *out){
    if(i<0 || i>=2)return ARES_UNIMPLEMENTED;
    Method m=NULL;AresStatus s=AresOwnMethod(names[i],@"layoutSubviews",@"v16@0:8",UIView.class,&m);
    if(s!=ARES_READY)return s;
    if(hooks[i] && method_getImplementation(m)!=hooks[i])return ARES_QUARANTINED;
    for(NSString *sel in @[@"photo",@"photoImageView",@"contentImage",@"restrictedTitle"]){
        s=AresOwnMethod(names[i],sel,@"@16@0:8",UIView.class,NULL);if(s!=ARES_READY)return s;
    }
    Class c=objc_lookUpClass(Photo.UTF8String);
    if(!c)return ARES_CLASS_MISSING;
    if(!AresVerifiedClassImage(c,Cedar,UUID))return ARES_HOST_CHANGED;
    for(NSString *sel in @[@"hidden",@"isPlaceholderPhoto",@"is_donut",@"isGif",@"can_edit"]){
        s=AresOwnMethod(Photo,sel,@"B16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    for(NSString *sel in @[@"restriction",@"blur_mask",@"originalVariant"]){
        s=AresOwnMethod(Photo,sel,@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    }
    Class variant=objc_lookUpClass("VKImageVariant");
    if(!variant || !AresVerifiedClassImage(variant,Cedar,UUID))return ARES_HOST_CHANGED;
    s=AresOwnMethod(@"VKImageVariant",@"src",@"@16@0:8",NSObject.class,NULL);if(s!=ARES_READY)return s;
    if(out)*out=m;return ARES_READY;
}
AresStatus AresPhotoExportStatus(void){
    if(!NSThread.isMainThread)return ARES_INIT_FAILED;
    if(!AresVerifiedHost())return ARES_HOST_CHANGED;
    if(quarantine)return ARES_QUARANTINED;
    id reason=NSBundle.mainBundle.infoDictionary[@"NSPhotoLibraryAddUsageDescription"];
    if(![reason isKindOfClass:NSString.class] || ![reason length])return ARES_INIT_FAILED;
    for(NSInteger i=0;i<2;i++){AresStatus s=Check(i,NULL);if(s!=ARES_READY)return s;}
    return ARES_READY;
}
BOOL AresPhotoExportEnabled(void){return enabled && AresPhotoExportStatus()==ARES_READY;}
static id Get(id target,NSString *name,NSString *selector,Class base){
    if(!Exact(target,name))return nil;
    Method m=NULL;if(AresOwnMethod(name,selector,@"@16@0:8",base,&m)!=ARES_READY)return nil;
    return ((id(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static BOOL Flag(id target,NSString *selector,BOOL fallback){
    if(!Exact(target,Photo))return fallback;
    Method m=NULL;if(AresOwnMethod(Photo,selector,@"B16@0:8",NSObject.class,&m)!=ARES_READY)return fallback;
    return ((BOOL(*)(id,SEL))method_getImplementation(m))(target,method_getName(m));
}
static UITableViewCell *Cell(UIView *view,NSIndexPath **indexOut){
    if(!view.window || !view.userInteractionEnabled || view.window.windowScene.activationState!=UISceneActivationStateForegroundActive)return nil;
    CGRect rect=[view convertRect:view.bounds toView:view.window];
    if(CGRectIsEmpty(rect)||!CGRectContainsRect(view.window.bounds,rect))return nil;
    UITableViewCell *cell=nil;UITableView *table=nil;
    for(UIView *v=view;v;v=v.superview){
        if(v.hidden || v.alpha<0.99)return nil;
        if((v.clipsToBounds || [v isKindOfClass:UIScrollView.class]) && !CGRectContainsRect([v convertRect:v.bounds toView:view.window],rect))return nil;
        if([v isKindOfClass:UITableViewCell.class]){
            if(cell || !Exact(v,@"PostListTableViewCell"))return nil;
            cell=(UITableViewCell *)v;
        }
        if([v isKindOfClass:UITableView.class]){table=(UITableView *)v;break;}
    }
    NSIndexPath *index=table&&cell?[table indexPathForCell:cell]:nil;
    if(!index || [table cellForRowAtIndexPath:index]!=cell || ![view isDescendantOfView:cell.contentView])return nil;
    if(indexOut)*indexOut=index;return cell;
}
static UIImage *EligibleImage(UIView *view,id *photoOut){
    NSInteger i=Kind(view);if(i<0 || !AresPhotoExportEnabled() || !Cell(view,NULL))return nil;
    id photo=Get(view,names[i],@"photo",UIView.class);
    if(!Exact(photo,Photo) || !AresVerifiedClassImage(object_getClass(photo),Cedar,UUID))return nil;
    // Conservative initial scope: native edit permission and no hidden/blurred/restricted media.
    if(!Flag(photo,@"can_edit",NO) || Flag(photo,@"isGif",YES) ||
       !AresProfilePhotoEligible(YES,Flag(photo,@"hidden",YES),Flag(photo,@"isPlaceholderPhoto",YES),
          Flag(photo,@"is_donut",YES),Get(photo,Photo,@"restriction",NSObject.class)!=nil,
          Get(photo,Photo,@"blur_mask",NSObject.class)!=nil) ||
       Get(view,names[i],@"restrictedTitle",UIView.class)!=nil)return nil;
    id imageView=Get(view,names[i],@"photoImageView",UIView.class);
    if(![imageView isKindOfClass:UIImageView.class] || ![imageView isDescendantOfView:view])return nil;
    for(UIView *v=imageView;v && v!=view;v=v.superview)if(v.hidden || v.alpha<0.99)return nil;
    UIImage *image=Get(view,names[i],@"contentImage",UIView.class);
    if(![image isKindOfClass:UIImage.class] || image!=((UIImageView *)imageView).image || !image.CGImage || image.images.count)return nil;
    if(!AresPostImageSizeAllowed(CGImageGetWidth(image.CGImage),CGImageGetHeight(image.CGImage),1))return nil;
    if(photoOut)*photoOut=photo;return image;
}
static NSURL *OriginalURL(id photo){
    id variant=Get(photo,Photo,@"originalVariant",NSObject.class);
    if(!Exact(variant,@"VKImageVariant") || !AresVerifiedClassImage(object_getClass(variant),Cedar,UUID))return nil;
    return AresProfileImageURL(Get(variant,@"VKImageVariant",@"src",NSObject.class));
}
static void Result(UIViewController *p,NSString *message){
    if(!p.viewIfLoaded.window || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Скачать фото" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Готово" style:UIAlertActionStyleCancel handler:nil]];[p presentViewController:a animated:YES completion:nil];
}
static void Save(UIView *view,UITableViewCell *expected,NSIndexPath *expectedIndex,id expectedPhoto,UIImage *expectedImage){
    if(saving || !expected || !expectedPhoto || !expectedImage || !AresPhotoExportEnabled())return;
    NSIndexPath *index=nil;id photo=nil;
    if(Cell(view,&index)!=expected || ![index isEqual:expectedIndex] ||
       EligibleImage(view,&photo)!=expectedImage || photo!=expectedPhoto)return;
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator || ![view isDescendantOfView:p.viewIfLoaded])return;
    saving=YES;__weak UIViewController *wp=p;__weak UIView *wv=view;__weak UITableViewCell *wc=expected;
    void (^finish)(NSString *)=^(NSString *message){dispatch_async(dispatch_get_main_queue(),^{saving=NO;Result(wp,message);});};
    void (^write)(PHAuthorizationStatus)=^(PHAuthorizationStatus status){
        dispatch_async(dispatch_get_main_queue(),^{
            if(status!=PHAuthorizationStatusAuthorized && status!=PHAuthorizationStatusLimited){finish(@"Нет разрешения на добавление фото.");return;}
            NSIndexPath *now=nil;id currentPhoto=nil;
            UITableViewCell *old=wc;UIView *current=wv;
            if(!old || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive || !AresPhotoExportEnabled() ||
               Cell(current,&now)!=old || ![now isEqual:expectedIndex] || EligibleImage(current,&currentPhoto)!=expectedImage || currentPhoto!=expectedPhoto){
                finish(@"Фото изменилось. Повторите сохранение.");return;
            }
            NSURL *url=OriginalURL(currentPhoto);
            if(url){
                // The native model remains the sole URL source; no guessed variants, cookies,
                // playback caches, hidden content or access flags. Revalidate at completion.
                BOOL started=AresStartPhotoTransfer(wp,url,^BOOL{
                    NSIndexPath *latest=nil;id latestPhoto=nil;UIView *v=wv;UITableViewCell *c=wc;
                    return c && AresPhotoExportEnabled() && Cell(v,&latest)==c && [latest isEqual:expectedIndex] &&
                      EligibleImage(v,&latestPhoto)==expectedImage && latestPhoto==expectedPhoto && [OriginalURL(latestPhoto) isEqual:url];
                },finish);
                if(!started)finish(@"Не удалось начать загрузку оригинала. Проверьте свободное место и повторите попытку.");
                return;
            }
            [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{[PHAssetChangeRequest creationRequestForAssetFromImage:expectedImage];}
                completionHandler:^(BOOL success,NSError *error){finish(success?@"Загруженное изображение сохранено в галерею (оригинал недоступен).":@"Не удалось сохранить фото.");}];
        });
    };
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    if(status==PHAuthorizationStatusNotDetermined)[PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:write];else write(status);
}

@interface AresPhotoSnapshot:NSObject
@property(nonatomic,weak) UIView *view;
@property(nonatomic,weak) id photo;
@property(nonatomic,weak) UIImage *image;
@property(nonatomic,copy) NSURL *url;
@end
@implementation AresPhotoSnapshot
@end
// Only a single current native cell is enumerated. Unknown/ineligible exact photo
// views invalidate the batch rather than silently skipping a candidate.
static NSArray<AresPhotoSnapshot *> *Batch( UITableViewCell *cell,NSIndexPath *expectedIndex){
    if(!cell || !expectedIndex || !AresPhotoExportEnabled())return nil;
    NSMutableArray<UIView *> *queue=[NSMutableArray arrayWithObject:cell.contentView];
    NSMutableArray<AresPhotoSnapshot *> *found=[NSMutableArray array];
    NSMutableSet<NSValue *> *identities=[NSMutableSet set];
    NSMutableSet<NSURL *> *urls=[NSMutableSet set];
    for(NSUInteger i=0;i<queue.count;i++){
        UIView *v=queue[i];
        if([v isKindOfClass:UITableViewCell.class] || [v isKindOfClass:UICollectionViewCell.class] || [v isKindOfClass:UIScrollView.class])return nil;
        if(Kind(v)>=0){
            NSIndexPath *index=nil;id photo=nil;
            if(Cell(v,&index)!=cell || ![index isEqual:expectedIndex])return nil;
            UIImage *image=EligibleImage(v,&photo);
            NSURL *url=photo?OriginalURL(photo):nil;
            if(!image || !url || found.count>=AresPhotoBatchLimit())return nil;
            NSValue *identity=[NSValue valueWithNonretainedObject:photo];
            if([identities containsObject:identity] || [urls containsObject:url])return nil;
            [identities addObject:identity];[urls addObject:url];
            AresPhotoSnapshot *s=[AresPhotoSnapshot new];s.view=v;s.photo=photo;s.image=image;s.url=url;[found addObject:s];
            // The exact photo view is an atomic unit; don't traverse its internals.
            continue;
        }
        if(queue.count+v.subviews.count>256)return nil;
        [queue addObjectsFromArray:v.subviews];
    }
    return found.count>=2?[found copy]:nil;
}
static BOOL BatchMatches(UITableViewCell *cell,NSIndexPath *index,NSArray<AresPhotoSnapshot *> *snapshot){
    NSArray<AresPhotoSnapshot *> *current=Batch(cell,index);
    if(!current || current.count!=snapshot.count)return NO;
    for(NSUInteger i=0;i<current.count;i++){
        AresPhotoSnapshot *a=current[i],*b=snapshot[i];
        if(!b.view || !b.photo || !b.image || a.view!=b.view || a.photo!=b.photo || a.image!=b.image || ![a.url isEqual:b.url])return NO;
    }
    return YES;
}
static NSString *BatchTitle(NSUInteger count){
    return [NSString stringWithFormat:@"Скачать все %d фото",(int)count];
}
static void SaveBatch(UIView *view,UITableViewCell *cell,NSIndexPath *index,NSArray<AresPhotoSnapshot *> *snapshot){
    if(saving || !view || !BatchMatches(cell,index,snapshot))return;
    UIViewController *p=AresVisiblePresenter();
    if(!p || p.presentedViewController || p.isBeingDismissed || p.transitionCoordinator || ![view isDescendantOfView:p.viewIfLoaded])return;
    __weak UITableViewCell *wc=cell;__weak UIViewController *wp=p;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:BatchTitle(snapshot.count)
        message:[NSString stringWithFormat:@"Сохранить оригиналы %lu доступных фотографий из текущей ячейки публикации? Остальные части публикации не включены.",(unsigned long)snapshot.count]
        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Скачать" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
            if(saving || !BatchMatches(wc,index,snapshot) || !wp.viewIfLoaded.window || wp.presentedViewController)return;
            saving=YES;
            void (^finish)(NSString *)=^(NSString *message){dispatch_async(dispatch_get_main_queue(),^{saving=NO;Result(wp,message);});};
            void (^write)(PHAuthorizationStatus)=^(PHAuthorizationStatus status){
                dispatch_async(dispatch_get_main_queue(),^{
                    if(status!=PHAuthorizationStatusAuthorized && status!=PHAuthorizationStatusLimited){finish(@"Нет разрешения на добавление фото.");return;}
                    if(!BatchMatches(wc,index,snapshot) || UIApplication.sharedApplication.applicationState!=UIApplicationStateActive){finish(@"Состав фотографий изменился.");return;}
                    NSMutableArray<NSURL *> *urls=[NSMutableArray array];
                    for(AresPhotoSnapshot *s in snapshot)[urls addObject:s.url];
                    BOOL started=AresStartPhotoBatchTransfer(wp,urls,^BOOL{return BatchMatches(wc,index,snapshot);},finish);
                    if(!started)finish(@"Не удалось начать групповую загрузку. Проверьте свободное место.");
                });
            };
            PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
            if(status==PHAuthorizationStatusNotDetermined)[PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:write];else write(status);
        });
    }]];
    [p presentViewController:a animated:YES completion:nil];
}
@interface AresPhotoBinding:NSObject<UIContextMenuInteractionDelegate>
@property(nonatomic,weak) UIView *view;
@property(nonatomic,strong) UIContextMenuInteraction *interaction;
@end
@implementation AresPhotoBinding
- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction configurationForMenuAtLocation:(CGPoint)point{
    UIView *view=self.view;NSIndexPath *index=nil;id photo=nil;
    UITableViewCell *cell=Cell(view,&index);UIImage *image=EligibleImage(view,&photo);
    if(!cell || !image || !photo || interaction!=self.interaction)return nil;
    __weak UIView *wv=view;__weak UITableViewCell *wc=cell;__weak id wp=photo;__weak UIImage *wi=image;
    NSIndexPath *snapshot=[index copy];
    NSArray<AresPhotoSnapshot *> *batch=Batch(cell,snapshot);
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested){
        UIAction *a=[UIAction actionWithTitle:@"Скачать фото" image:[UIImage systemImageNamed:@"arrow.down.to.line"] identifier:@"AresVK.DownloadImage" handler:^(UIAction *action){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{Save(wv,wc,snapshot,wp,wi);});
        }];
        NSMutableArray<UIMenuElement *> *items=[NSMutableArray arrayWithArray:suggested?:@[]];[items addObject:a];
        if(batch.count>=2)[items addObject:[UIAction actionWithTitle:BatchTitle(batch.count) image:[UIImage systemImageNamed:@"square.on.square"] identifier:@"AresVK.DownloadAllImages" handler:^(UIAction *action){
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,350*NSEC_PER_MSEC),dispatch_get_main_queue(),^{SaveBatch(wv,wc,snapshot,batch);});
        }]];
        return [UIMenu menuWithTitle:@"" children:items];
    }];
}
@end
static void Remove(UIView *view){
    AresPhotoBinding *b=objc_getAssociatedObject(view,&BindingKey);if(!b)return;
    [view removeInteraction:b.interaction];objc_setAssociatedObject(view,&BindingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[views removeObject:view];
}
static void Attach(UIView *view){
    if(!NSThread.isMainThread)return;
    if(!AresPhotoExportEnabled() || !EligibleImage(view,NULL)){Remove(view);return;}
    if(objc_getAssociatedObject(view,&BindingKey))return;
    UITableViewCell *cell=Cell(view,NULL);
    for(UIView *v=view;v;v=v.superview){
        for(id i in v.interactions)if([i isKindOfClass:UIContextMenuInteraction.class] || [i isKindOfClass:UIEditMenuInteraction.class])return;
        for(UIGestureRecognizer *g in v.gestureRecognizers)if(g.enabled && [g isKindOfClass:UILongPressGestureRecognizer.class])return;
        if(v==cell)break;
    }
    AresPhotoBinding *b=[AresPhotoBinding new];b.view=view;b.interaction=[[UIContextMenuInteraction alloc] initWithDelegate:b];
    [view addInteraction:b.interaction];objc_setAssociatedObject(view,&BindingKey,b,OBJC_ASSOCIATION_RETAIN_NONATOMIC);[views addObject:view];
}
static AresStatus Install(NSInteger i){
    Method m=NULL;AresStatus s=Check(i,&m);if(s!=ARES_READY)return s;if(hooks[i])return ARES_READY;
    IMP original=method_getImplementation(m);SEL cmd=method_getName(m);Class exact=objc_lookUpClass(names[i].UTF8String);
    if(!original || !exact)return ARES_INIT_FAILED;
    IMP hook=imp_implementationWithBlock(^void(UIView *view){((void(*)(id,SEL))original)(view,cmd);if(object_getClass(view)==exact)Attach(view);});
    if(!hook)return ARES_INIT_FAILED;
    if(!AresInstallIMP(m,original,hook)){imp_removeBlock(hook);return ARES_QUARANTINED;}
    hooks[i]=hook;return ARES_READY;
}
AresState AresRequestPhotoExport(BOOL on){
    if(!NSThread.isMainThread)return AresRequest(ARES_INIT_FAILED,false);
    if(!on){enabled=NO;AresCancelIneligiblePhotoTransfer();for(UIView *v in views.allObjects)Remove(v);return AresRequest(AresPhotoExportStatus(),false);}
    AresStatus s=AresPhotoExportStatus();if(s!=ARES_READY)return AresRequest(s,true);
    if(!views)views=[NSHashTable weakObjectsHashTable];
    for(NSInteger i=0;i<2;i++){s=Install(i);if(s!=ARES_READY){enabled=NO;quarantine=YES;return AresRequest(s,true);}}
    enabled=YES;return AresRequest(ARES_READY,true);
}
