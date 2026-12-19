#import "TestHost.h"
#import "FixturePhase.h"
#import "PhotosFixture.h"
#import "AresRuntime.h"
#import "AresPreferences.h"
#import "AresFeedProjection.h"
#import "AresFeedPolicy.h"
#import "AresHiddenViewLease.h"
#import "AresBarItemLease.h"
#import "AresTextPolicy.h"
#import "AresProfilePolicy.h"
#import "AresPhotoFilePolicy.h"
#import "AresDirectAudioPolicy.h"
#import "AresVideoFilePolicy.h"
#import "AresMediaOperationLease.h"
#import "AresAudioExport.h"
#import "AresDocumentPicker.h"
#import "AresAudioExportFile.h"
#import <Photos/Photos.h>
#include <assert.h>
#include <mach/mach.h>
#import <QuartzCore/QuartzCore.h>

@interface AresFixturePost:NSObject
@property(nonatomic,copy) NSString *identifier,*title,*nativeType;
+ (instancetype)post:(NSString *)identifier title:(NSString *)title type:(NSString *)type;
@end
@implementation AresFixturePost
+ (instancetype)post:(NSString *)identifier title:(NSString *)title type:(NSString *)type{
    AresFixturePost *p=[self new];p.identifier=identifier;p.title=title;p.nativeType=type;return p;
}
@end
@interface AresFixtureForeignPost:AresFixturePost
@end
@implementation AresFixtureForeignPost
@end

// Own synthetic fixture models and public UIKit only. No private class
// impersonation, real account, production adapter activation, or host bypass.
NSData *AresFixtureWave(void);
@interface AresTestHostController:UIViewController
@property(nonatomic,strong) AresPreferences *preferences;
@property(nonatomic,strong) UIStackView *navigation,*controls,*content;
@property(nonatomic,strong) UILabel *heading,*status;
@property(nonatomic,strong) NSMutableDictionary<NSString *,UIButton *> *buttons;
@property(nonatomic,strong) NSMutableDictionary<NSString *,UISwitch *> *switches;
@property(nonatomic,copy) NSArray<AresFixturePost *> *posts,*visiblePosts;
@property(nonatomic,copy) NSArray<NSDictionary *> *messages,*stories,*profiles,*tracks,*videos;
@property(nonatomic,strong) NSMutableArray<AresHiddenViewLease *> *viewLeases;
@property(nonatomic,strong) AresBarItemLease *callLease;
@property(nonatomic,strong) UINavigationItem *chatNavigation;
@property(nonatomic,strong) UIBarButtonItem *audioCall,*videoCall;
@property(nonatomic,strong) UIView *promo,*warning;
@property(nonatomic,copy) NSString *screen,*copiedText;
@property(nonatomic) uint32_t feedMask;
@property(nonatomic) NSUInteger ordinaryActions,blockedActions;
@property(nonatomic) BOOL interactive,backgrounded,exportPending;
@property(nonatomic) NSUInteger backgroundCount,activationCount;
@property(nonatomic,strong) UILabel *lifecycle,*metrics;
@property(nonatomic) NSUInteger exportCount;
@property(nonatomic,copy) NSString *interactiveLaunchID;
@property(nonatomic,strong) AresAudioExportFile *interactiveStage;
@property(nonatomic,strong) NSURL *interactiveRoot;
@property(nonatomic,strong) AresMediaOperationLease *interactiveLease;
@property(nonatomic,strong) NSProgress *videoOperation;
@property(nonatomic,strong) UIProgressView *videoProgressView;
@property(nonatomic,strong) UILabel *videoStatusLabel;
@property(nonatomic,copy) NSString *videoStatus;
@property(nonatomic) float videoProgress;
@property(nonatomic) BOOL videoSaving;
- (void)beginFixtureExport;
- (void)finishFixtureExport:(NSString *)status;
- (void)verifyFixtureExport:(NSArray<NSURL *> *)urls;
- (void)beginFixtureVideo;
- (void)cancelFixtureVideo;
- (void)updateFixtureVideo;
- (void)updateLifecycle;
- (void)runNavigationBenchmark;
- (void)verifyLocalExport;
- (void)show:(NSString *)screen;
- (void)refresh;
- (void)releaseVisibility;
- (UIButton *)action:(NSString *)identifier title:(NSString *)title perform:(void (^)(void))perform;
@end
@implementation AresTestHostController
- (UILabel *)label:(NSString *)text{
    UILabel *label=[UILabel new];label.numberOfLines=0;label.text=text;
    label.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    return label;
}
- (UIButton *)action:(NSString *)identifier title:(NSString *)title perform:(void (^)(void))perform{
    UIButton *b=[UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];b.accessibilityIdentifier=identifier;
    [b addAction:[UIAction actionWithHandler:^(UIAction *action){perform();}] forControlEvents:UIControlEventTouchUpInside];
    self.buttons[identifier]=b;return b;
}
- (void)viewDidLoad{
    [super viewDidLoad];self.view.backgroundColor=UIColor.systemBackgroundColor;
    self.buttons=[NSMutableDictionary dictionary];self.switches=[NSMutableDictionary dictionary];self.viewLeases=[NSMutableArray array];
    self.posts=@[[AresFixturePost post:@"p1" title:@"Обычная публикация" type:@"VKPost"],
        [AresFixturePost post:@"p2" title:@"Рекомендуемые друзья" type:@"VKFeedFriends"],
        [AresFixturePost post:@"p3" title:@"Реклама" type:@"VKFeedAds"],
        [AresFixturePost post:@"p4" title:@"Клипы" type:@"_TtC7KUCedar14FeedClipsBlock"],
        [AresFixturePost post:@"p5" title:@"Видео" type:@"_TtC7KUCedar26FeedVideosRecommendedBlock"],
        [AresFixturePost post:@"p6" title:@"Вторая публикация" type:@"VKPost"]];
    self.messages=@[@{@"id":@"m1",@"text":@"Тестовое сообщение"},@{@"id":@"m2",@"text":@"Голосовое сообщение",@"kind":@"voice"},@{@"id":@"m3",@"text":@"Групповой чат"}];
    self.stories=@[@{@"id":@"s1",@"title":@"Моя фотография",@"edit":@YES},@{@"id":@"s2",@"title":@"Чужая история",@"edit":@NO}];
    self.profiles=@[@{@"id":@"101",@"name":@"Тестовый пользователь",@"visible":@YES,@"mobile":@YES},@{@"id":@"102",@"name":@"Скрытый статус",@"visible":@NO,@"mobile":@NO}];
    self.tracks=@[@{@"id":@"a1",@"title":@"Тестовый трек",@"url":@"https://example.test/track.wav",@"export":@YES},
                  @{@"id":@"a2",@"title":@"Ограниченный трек",@"url":@"https://example.test/track.m4a",@"export":@NO}];
    self.videos=@[@{@"id":@"v1",@"title":@"Тестовое видео",@"url":@"https://example.test/video.mp4",@"export":@YES},
                  @{@"id":@"v2",@"title":@"Ограниченный клип",@"url":@"https://example.test/clip.mp4",@"export":@NO}];
    UIScrollView *scroll=[UIScrollView new];scroll.translatesAutoresizingMaskIntoConstraints=NO;[self.view addSubview:scroll];
    UIStackView *all=[[UIStackView alloc] init];all.axis=UILayoutConstraintAxisVertical;all.spacing=8;all.translatesAutoresizingMaskIntoConstraints=NO;
    [scroll addSubview:all];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [all.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:8],
        [all.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-8],
        [all.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:12],
        [all.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-12],
        [all.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-24]]];
    self.heading=[self label:@"AresVK Test Host — искусственные данные"];
    self.heading.accessibilityIdentifier=@"host.heading";[all addArrangedSubview:self.heading];
    self.navigation=[UIStackView new];self.navigation.axis=UILayoutConstraintAxisVertical;[all addArrangedSubview:self.navigation];
    if(self.interactive){self.lifecycle=[self label:@""];self.lifecycle.accessibilityIdentifier=@"host.lifecycle";[all addArrangedSubview:self.lifecycle];[self updateLifecycle];}
    self.controls=[UIStackView new];self.controls.axis=UILayoutConstraintAxisVertical;[all addArrangedSubview:self.controls];
    self.content=[UIStackView new];self.content.axis=UILayoutConstraintAxisVertical;self.content.spacing=6;[all addArrangedSubview:self.content];
    self.status=[self label:@""];self.status.accessibilityIdentifier=@"host.status";[all addArrangedSubview:self.status];
    __weak AresTestHostController *weak=self;
    NSArray *pages=@[@[@"feed",@"Лента"],@[@"messages",@"Сообщения"],@[@"stories",@"Истории"],
                           @[@"profiles",@"Профили"],@[@"music",@"Музыка"],@[@"video",@"Видео и клипы"]];
    UIStackView *navRow=nil;
    for(NSUInteger i=0;i<pages.count;i++){
        NSArray *item=pages[i];NSString *key=item[0];
        if(i%3==0){navRow=[UIStackView new];navRow.distribution=UIStackViewDistributionFillEqually;navRow.spacing=4;[self.navigation addArrangedSubview:navRow];}
        [navRow addArrangedSubview:[self action:[@"nav." stringByAppendingString:key] title:item[1] perform:^{[weak show:key];}]];
    }
    for(NSArray *item in @[@[@"FeedCopy",@"Копирование текста"],@[@"HidePeerBanner",@"Скрыть промобаннер"],@[@"NoCallButton",@"Скрыть аудиозвонок"],@[@"ShowPlatform",@"Показывать доступный статус"]]){
        NSString *key=item[0];UISwitch *toggle=[UISwitch new];toggle.accessibilityIdentifier=[@"setting." stringByAppendingString:key];
        toggle.accessibilityLabel=item[1];
        [toggle setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [toggle setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [toggle setOn:[self.preferences.visualFeatures containsObject:key]];
        [toggle addAction:[UIAction actionWithHandler:^(UIAction *action){
            AresTestHostController *host=weak;if(!host)return;
            UISwitch *sender=host.switches[key];assert([host.preferences setVisualFeature:key enabled:sender.on]);[host refresh];
        }] forControlEvents:UIControlEventValueChanged];
        self.switches[key]=toggle;
        UIStackView *row=[[UIStackView alloc] initWithArrangedSubviews:@[[self label:item[1]],toggle]];
        row.alignment=UIStackViewAlignmentCenter;row.spacing=12;
        [row.heightAnchor constraintGreaterThanOrEqualToConstant:44].active=YES;
        [self.controls addArrangedSubview:row];
    }
    if(self.interactive){
        self.metrics=[self label:@""];self.metrics.accessibilityIdentifier=@"host.metrics";[all addArrangedSubview:self.metrics];
        [self.controls addArrangedSubview:[self action:@"host.benchmark" title:@"Тест навигации" perform:^{[weak runNavigationBenchmark];}]];
        [self.controls addArrangedSubview:[self action:@"host.reset" title:@"Сброс тестовых настроек" perform:^{
            AresTestHostController *host=weak;if(!host)return;[host.preferences reset];host.feedMask=0;[host refresh];
        }]];
    }
    [self show:@"feed"];
}
- (void)updateLifecycle{
    self.lifecycle.text=[NSString stringWithFormat:@"id=%@ active=%lu background=%lu",self.interactiveLaunchID?:@"none",(unsigned long)self.activationCount,(unsigned long)self.backgroundCount];
}
- (void)releaseVisibility{
    for(AresHiddenViewLease *lease in self.viewLeases)[lease restore];
    [self.viewLeases removeAllObjects];[self.callLease restore];self.callLease=nil;
}
- (void)show:(NSString *)screen{
    if(![screen isEqual:@"video"])[self cancelFixtureVideo];
    self.screen=screen;
    [self refresh];
}
- (void)refresh{
    [self releaseVisibility];
    for(UIView *v in self.content.arrangedSubviews){[self.content removeArrangedSubview:v];[v removeFromSuperview];}
    for(NSString *key in [self.buttons.allKeys copy])if([key hasPrefix:@"row."])[self.buttons removeObjectForKey:key];
    self.videoProgressView=nil;
    self.videoStatusLabel=nil;
    self.status.text=@"";self.copiedText=nil;
    self.heading.text=[@"AresVK Test Host — " stringByAppendingString:self.screen?:@"feed"];
    NSSet *enabled=self.preferences.visualFeatures;
    for(NSString *key in self.switches)[self.switches[key] setOn:[enabled containsObject:key] animated:NO];
    __weak AresTestHostController *weak=self;
    if([self.screen isEqual:@"feed"]){
        self.visiblePosts=AresProjectFeedPage(self.posts,AresFixturePost.class,self.feedMask,^uint32_t(id item){AresFixturePost *p=item;return AresFeedClassMask(p.nativeType.UTF8String);});
        for(AresFixturePost *p in self.visiblePosts){
            UITextView *text=[UITextView new];text.editable=NO;text.scrollEnabled=NO;text.text=p.title;
            text.accessibilityIdentifier=[@"post." stringByAppendingString:p.identifier];[self.content addArrangedSubview:text];
            NSString *snapshot=AresCopyablePostText(text.text,text.editable,YES);
            UIButton *action=[self action:[@"row." stringByAppendingString:p.identifier] title:@"Копировать" perform:^{
                AresTestHostController *host=weak;if(!host)return;
                if([host.preferences.visualFeatures containsObject:@"FeedCopy"] && AresPostTextStillMatches(snapshot,text.text,text.editable,YES)){
                    host.copiedText=snapshot;host.ordinaryActions++;host.status.text=@"Текст проверен";
                }else{host.blockedActions++;host.status.text=@"Действие недоступно";}
            }];[self.content addArrangedSubview:action];
        }
    }else if([self.screen isEqual:@"messages"]){
        for(NSDictionary *m in self.messages)[self.content addArrangedSubview:[self label:m[@"text"]]];
        self.promo=[self label:@"Предложение включить push"];self.promo.accessibilityIdentifier=@"messages.promo";
        self.warning=[self label:@"Важное предупреждение"];self.warning.accessibilityIdentifier=@"messages.warning";
        [self.content addArrangedSubview:self.promo];[self.content addArrangedSubview:self.warning];
        if([enabled containsObject:@"HidePeerBanner"]){
            AresHiddenViewLease *l=[AresHiddenViewLease acquireForOwner:self.content view:self.promo];if(l)[self.viewLeases addObject:l];
        }
        self.chatNavigation=[UINavigationItem new];
        self.audioCall=[[UIBarButtonItem alloc] initWithTitle:@"Аудио" style:UIBarButtonItemStylePlain target:self action:@selector(description)];
        self.videoCall=[[UIBarButtonItem alloc] initWithTitle:@"Видео" style:UIBarButtonItemStylePlain target:self action:@selector(description)];
        self.chatNavigation.rightBarButtonItems=@[self.audioCall,self.videoCall];
        if([enabled containsObject:@"NoCallButton"])self.callLease=[AresBarItemLease acquireForOwner:self.chatNavigation item:self.audioCall kind:0];
        if(self.interactive){UILabel *calls=[self label:self.audioCall.hidden?@"audio hidden; video visible":@"audio visible; video visible"];calls.accessibilityIdentifier=@"messages.calls";[self.content addArrangedSubview:calls];}
    }else if([self.screen isEqual:@"stories"]){
        for(NSDictionary *story in self.stories){
            [self.content addArrangedSubview:[self label:story[@"title"]]];
            [self.content addArrangedSubview:[self action:[@"row." stringByAppendingString:story[@"id"]] title:@"Проверить экспорт" perform:^{
                AresTestHostController *host=weak;if(!host)return;
                BOOL allowed=AresStoryPhotoPolicy(YES,[story[@"edit"] boolValue],YES,NO,0);
                if(allowed)host.ordinaryActions++;else host.blockedActions++;
                host.status.text=allowed?@"Разрешённый тестовый материал":@"Нет права экспорта";
            }]];
        }
    }else if([self.screen isEqual:@"profiles"]){
        for(NSDictionary *profile in self.profiles){
            NSString *identifier=AresProfileIdentifier(profile[@"id"]);assert(identifier);
            [self.content addArrangedSubview:[self label:profile[@"name"]]];
            if([enabled containsObject:@"ShowPlatform"]){
                NSString *platform=AresProfilePlatformText([profile[@"visible"] boolValue],[profile[@"mobile"] boolValue],NO);
                if(platform){UILabel *label=[self label:platform];label.accessibilityIdentifier=[@"platform." stringByAppendingString:identifier];[self.content addArrangedSubview:label];}
            }
        }
    }else if([self.screen isEqual:@"music"] || [self.screen isEqual:@"video"]){
        BOOL music=[self.screen isEqual:@"music"];
        if(music && self.interactive){
            [self.content addArrangedSubview:[self action:@"row.export" title:@"Экспорт тестового WAV" perform:^{[weak beginFixtureExport];}]];
            [self.content addArrangedSubview:[self action:@"row.verify_export" title:@"Проверить сохранённый WAV" perform:^{[weak verifyLocalExport];}]];
        }
        for(NSDictionary *media in music?self.tracks:self.videos){
            [self.content addArrangedSubview:[self label:media[@"title"]]];
            [self.content addArrangedSubview:[self action:[@"row." stringByAppendingString:media[@"id"]] title:@"Проверить экспорт" perform:^{
                AresTestHostController *host=weak;if(!host)return;
                BOOL permitted=[media[@"export"] boolValue];
                BOOL allowed=music?(AresDirectAudioURL(media[@"url"]) && AresAudioExportEligible(AresAudioKindMusic,YES,permitted,!permitted,NO)):
                  (AresDirectVideoURL(media[@"url"]) && AresVideoExportEligible(YES,permitted,!permitted,NO));
                if(allowed)host.ordinaryActions++;else host.blockedActions++;
                host.status.text=allowed?@"Разрешённый тестовый материал":@"Нет права экспорта";
            }]];
            if(!music && self.interactive && [media[@"id"] isEqual:@"v1"]){
                [self.content addArrangedSubview:[self action:@"row.video_save" title:@"Сохранить тестовое видео в «Фото»"
                    perform:^{[weak beginFixtureVideo];}]];
                self.videoProgressView=[[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
                self.videoProgressView.isAccessibilityElement=YES;
                self.videoProgressView.accessibilityIdentifier=@"video.export.progress";
                self.videoProgressView.accessibilityLabel=@"Копирование тестового видео";
                [self.content addArrangedSubview:self.videoProgressView];
                self.videoStatusLabel=[self label:@""];
                self.videoStatusLabel.accessibilityIdentifier=@"video.export.status";
                [self.content addArrangedSubview:self.videoStatusLabel];
                [self.content addArrangedSubview:[self action:@"row.video_cancel" title:@"Отменить сохранение видео"
                    perform:^{[weak cancelFixtureVideo];}]];
                [self updateFixtureVideo];
            }
        }
    }
    [self.view setNeedsLayout];[self.view layoutIfNeeded];
}
// Test-only resource measurements. Resident footprint is observational, not
// a leak verdict. Compare identical simulator/runtime/build configurations.
static uint64_t FixtureFootprint(void){
    task_vm_info_data_t info={0};
    mach_msg_type_number_t count=TASK_VM_INFO_COUNT;
    if(task_info(mach_task_self(),TASK_VM_INFO,(task_info_t)&info,&count)!=KERN_SUCCESS)return 0;
    return info.phys_footprint;
}
- (void)runNavigationBenchmark{
    if(!self.interactive || self.exportPending || self.videoOperation || self.backgrounded)return;
    UIButton *button=self.buttons[@"host.benchmark"];
    if(!button.enabled)return;
    button.enabled=NO;
    self.metrics.text=@"Benchmark running";
    NSString *previous=self.screen;
    [self show:@"messages"];[self show:@"feed"]; // warm-up
    NSPointerArray *retiredViews=[NSPointerArray weakObjectsPointerArray];
    NSPointerArray *retiredItems=[NSPointerArray weakObjectsPointerArray];
    uint64_t before=FixtureFootprint();
    CFTimeInterval start=CACurrentMediaTime();
    NSUInteger released=0;
    for(NSUInteger i=0;i<60;i++){@autoreleasepool{
        [self show:@"messages"];
        __weak UIView *old=self.promo;
        __weak UIBarButtonItem *call=self.audioCall;
        if(!old || !call){
            [self show:previous];
            self.metrics.text=@"Benchmark unavailable";
            button.enabled=YES;
            return;
        }
        [retiredViews addPointer:(__bridge void *)old];
        [retiredItems addPointer:(__bridge void *)call];
        [self show:@"feed"];
        // The fixture retains its current message objects until explicitly
        // releasing them. No production view ownership is altered.
        self.promo=nil;self.warning=nil;self.audioCall=nil;self.videoCall=nil;self.chatNavigation=nil;
        if(!old && !call)released++;
    }}
    double elapsed=(CACurrentMediaTime()-start)*1000.0;
    uint64_t after=FixtureFootprint();
    [self show:previous];
    // Sample the same objects once UIKit has had time to finish the layout pass.
    CFTimeInterval settlingStart=CACurrentMediaTime();
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,250*NSEC_PER_MSEC),dispatch_get_main_queue(),^{
        NSUInteger settled=0,views=0,items=0;
        for(NSUInteger i=0;i<60;i++){
            BOOL viewReleased=[retiredViews pointerAtIndex:i]==NULL;
            BOOL itemReleased=[retiredItems pointerAtIndex:i]==NULL;
            if(viewReleased)views++;
            if(itemReleased)items++;
            if(viewReleased && itemReleased)settled++;
        }
        NSDictionary *report=@{@"cycles":@60,@"elapsed_ms":@(elapsed),@"footprint_before":@(before),
            @"footprint_after":@(after),@"immediate_release_cycles":@(released),
            @"footprint_after_settling":@(FixtureFootprint()),@"settling_ms":@((CACurrentMediaTime()-settlingStart)*1000.0),
            @"settled_release_cycles":@(settled),@"settled_views":@(views),@"settled_bar_items":@(items),
            @"scope":@"synthetic UIKit host; not device performance",
            @"os_version":UIDevice.currentDevice.systemVersion,@"model":UIDevice.currentDevice.model};
        NSURL *documents=[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
        NSData *data=[NSJSONSerialization dataWithJSONObject:report options:NSJSONWritingPrettyPrinted error:nil];
        BOOL written=data && [data writeToURL:[documents URLByAppendingPathComponent:@"ares-navigation-metrics.json"] options:NSDataWritingAtomic error:nil];
        self.metrics.text=written?@"Benchmark recorded: 60 cycles":@"Benchmark unavailable";
        button.enabled=YES;
    });
}
static NSURL *FixtureExportDirectory(void){
    NSURL *documents=[NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    return [documents URLByAppendingPathComponent:@"AresVK Export Tests" isDirectory:YES];
}
static NSString *const FixtureExportFolderMarker=@"AresVK Test Folder.txt";
static NSURL *FixtureExportFile(void){
    return [FixtureExportDirectory() URLByAppendingPathComponent:@"AresVK fixture.wav"];
}
static BOOL FixtureWaveMatches(NSURL *url){
    NSNumber *size=nil,*regular=nil,*link=nil;
    NSData *original=AresFixtureWave();
    return [url getResourceValue:&size forKey:NSURLFileSizeKey error:nil] &&
        size.unsignedLongLongValue==original.length &&
        [url getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] && regular.boolValue &&
        [url getResourceValue:&link forKey:NSURLIsSymbolicLinkKey error:nil] && !link.boolValue &&
        [[NSData dataWithContentsOfURL:url] isEqual:original];
}
- (void)verifyLocalExport{
    if(!self.interactive)return;
    if(self.exportPending){self.status.text=@"Export still pending";NSLog(@"ARES_FILES_VERIFY pending export");return;}
    NSURL *url=FixtureExportFile();
    BOOL verified=FixtureWaveMatches(url);
    NSArray *names=[NSFileManager.defaultManager contentsOfDirectoryAtPath:FixtureExportDirectory().path error:nil];
    NSLog(@"ARES_FILES_VERIFY expected=%@ names=%@ bytes_match=%d",url.lastPathComponent,names,verified);
    if(verified)self.status.text=@"Saved WAV bytes verified";
    else if(names && (names.count==0 || [names isEqualToArray:@[FixtureExportFolderMarker]]))self.status.text=@"No saved WAV";
    else self.status.text=@"Saved WAV not verified";
}
- (void)updateFixtureVideo{
    BOOL pending=self.videoOperation!=nil;
    self.buttons[@"row.video_save"].enabled=!pending;
    UIButton *cancel=self.buttons[@"row.video_cancel"];
    cancel.hidden=!pending || self.videoSaving;
    cancel.enabled=!self.videoOperation.cancelled;
    self.videoProgressView.hidden=!pending && self.videoProgress==0;
    [self.videoProgressView setProgress:self.videoProgress animated:NO];
    self.videoProgressView.accessibilityValue=[NSNumberFormatter localizedStringFromNumber:@(self.videoProgress)
                                                                               numberStyle:NSNumberFormatterPercentStyle];
    self.videoStatusLabel.text=self.videoStatus;
    self.videoStatusLabel.hidden=!self.videoStatus.length;
}
- (void)cancelFixtureVideo{
    if(!self.videoOperation || self.videoOperation.cancelled || self.videoSaving)return;
    [self.videoOperation cancel];
    self.videoStatus=@"Отмена сохранения видео…";
    [self updateFixtureVideo];
}
- (void)beginFixtureVideo{
    if(!self.interactive || self.backgrounded || self.videoOperation || self.presentedViewController ||
       !self.view.window || ![self.screen isEqual:@"video"])return;
    AresMediaOperationLease *lease=[AresMediaOperationLease acquire];
    if(!lease){
        self.videoStatus=@"Дождитесь завершения текущего экспорта";
        [self updateFixtureVideo];
        return;
    }

    NSProgress *operation=[NSProgress progressWithTotalUnitCount:1];
    self.videoOperation=operation;
    self.videoProgress=0;
    PHAuthorizationStatus status=[PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    self.videoStatus=status==PHAuthorizationStatusNotDetermined?@"Ожидание разрешения «Фото»…":@"Подготовка видео…";
    [self updateFixtureVideo];
    void (^start)(void)=^{
        AresExportFixtureVideo(operation,^(uint64_t copied,uint64_t total){
            self.videoProgress=(float)((double)copied/(double)total);
            self.videoStatus=@"Копирование видео…";
            [self updateFixtureVideo];
        },^{
            self.videoSaving=YES;
            self.videoStatus=@"Сохранение в «Фото»…";
            [self updateFixtureVideo];
        },^(AresFixtureVideoResult result){
            [lease releaseReservation];
            self.videoOperation=nil;
            self.videoSaving=NO;
            switch(result){
                case AresFixtureVideoSaved: self.videoStatus=@"Тестовое видео сохранено в «Фото»"; break;
                case AresFixtureVideoCancelled: self.videoStatus=@"Сохранение видео отменено"; break;
                case AresFixtureVideoPermissionDenied: self.videoStatus=@"Нет разрешения на добавление в «Фото»"; break;
                case AresFixtureVideoFailed: self.videoStatus=@"Не удалось завершить экспорт видео"; break;
            }
            if(result!=AresFixtureVideoSaved)self.videoProgress=0;
            [self updateFixtureVideo];
        });
    };
    if(status==PHAuthorizationStatusNotDetermined){
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus decided){
            dispatch_async(dispatch_get_main_queue(),start);
        }];
        return;
    }
    start();
}
- (void)beginFixtureExport{
    if(!self.interactive || self.exportPending || self.presentedViewController || !self.view.window)return;
    AresMediaOperationLease *lease=[AresMediaOperationLease acquire];if(!lease)return;
    self.interactiveLease=lease;self.exportPending=YES;self.exportCount++;self.status.text=@"Preparing WAV";
    NSURL *root=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString] isDirectory:YES];
    self.interactiveRoot=root;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSFileManager *fm=NSFileManager.defaultManager;
        NSURL *source=[root URLByAppendingPathComponent:@"source.wav"];
        BOOL ok=[fm createDirectoryAtURL:root withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil] &&
            [AresFixtureWave() writeToURL:source atomically:YES];
        AresAudioExportFile *staged=ok?[AresAudioExportFile stageAudioAtURL:source trackName:@"AresVK fixture" temporaryRoot:root error:nil]:nil;
        dispatch_async(dispatch_get_main_queue(),^{
            self.interactiveStage=staged;
            if(!staged || self.backgrounded || self.presentedViewController || !self.view.window ||
               ![self.screen isEqual:@"music"]){[self finishFixtureExport:@"Export unavailable"];return;}
            UIDocumentPickerViewController *picker=AresMakeAudioExportPicker(staged);
            if(!picker){[self finishFixtureExport:@"Export unavailable"];return;}
            // Start at the container: the test/user must select the destination
            // through Files rather than rely on a restored leaf-folder hint.
            picker.directoryURL=FixtureExportDirectory().URLByDeletingLastPathComponent;
            self.status.text=@"Picker open";
            NSLog(@"ARES_FILES_PICKER file=%@ requested_folder=%@",staged.fileURL.lastPathComponent,FixtureExportDirectory().lastPathComponent);
            AresPresentDocumentPicker(self,picker,^(AresDocumentPickerResult result,NSArray<NSURL *> *urls){
                switch(result){
                    case AresDocumentPicked: [self verifyFixtureExport:urls]; break;
                    case AresDocumentCancelled: [self finishFixtureExport:@"Export cancelled"]; break;
                    case AresDocumentDismissed: [self finishFixtureExport:@"Export dismissed"]; break;
                    case AresDocumentUnavailable: [self finishFixtureExport:@"Export unavailable"]; break;
                }
            });
        });
    });
}
- (void)finishFixtureExport:(NSString *)status{
    if(!self.exportPending)return;
    self.exportPending=NO;
    NSFileManager *fm=NSFileManager.defaultManager;
    NSURL *root=self.interactiveRoot;
    if(self.interactiveStage && !FixtureWaveMatches([root URLByAppendingPathComponent:@"source.wav"]))
        status=@"Original WAV changed";
    [self.interactiveStage discard];self.interactiveStage=nil;
    if(root){
        [fm removeItemAtURL:root error:nil];
        if([fm fileExistsAtPath:root.path])status=@"Staging cleanup failed";
    }
    self.interactiveRoot=nil;
    [self.interactiveLease releaseReservation];self.interactiveLease=nil;
    self.status.text=status;NSLog(@"ARES_FILES_FINISH %@",status);
}
- (void)verifyFixtureExport:(NSArray<NSURL *> *)urls{
    BOOL verified=NO;
    if(urls.count==1 && urls.firstObject.isFileURL){
        NSURL *url=urls.firstObject;BOOL scoped=[url startAccessingSecurityScopedResource];
        NSURL *expected=FixtureExportFile();
        BOOL correctPath=[url.URLByResolvingSymlinksInPath.path isEqual:expected.URLByResolvingSymlinksInPath.path];
        verified=correctPath && FixtureWaveMatches(expected);
        NSLog(@"ARES_FILES_PICKED name=%@ parent=%@ exact=%d bytes_match=%d",
              url.lastPathComponent,url.URLByDeletingLastPathComponent.lastPathComponent,correctPath,verified);
        if(scoped)[url stopAccessingSecurityScopedResource];
    }
    [self finishFixtureExport:verified?@"Export verified":@"Export destination unverified"];
}
@end
UIViewController *AresMakeInteractiveTestHost(void){
    assert(NSThread.isMainThread && !AresVerifiedHost());
    AresTestHostController *host=[AresTestHostController new];host.interactive=YES;host.interactiveLaunchID=NSUUID.UUID.UUIDString;
    NSString *suite=@"org.aresvk.fixture.interactive.v1";
    NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:suite];assert(ud);
    if([NSProcessInfo.processInfo.arguments containsObject:@"--ares-interactive-reset"]){
        [ud removePersistentDomainForName:suite];
        // Keep the Files provider's folder identity stable between test launches.
        // Reset only the known exported fixture.
        [NSFileManager.defaultManager removeItemAtURL:FixtureExportFile() error:nil];
    }
    assert([NSFileManager.defaultManager createDirectoryAtURL:FixtureExportDirectory() withIntermediateDirectories:YES attributes:nil error:nil]);
    // Keep an actual visible item in the test folder so Files can discover it
    // on a cold provider mount. The export path and WAV remain system-owned.
    NSURL *marker=[FixtureExportDirectory() URLByAppendingPathComponent:FixtureExportFolderMarker];
    assert([@"AresVK Test Host folder" writeToURL:marker atomically:YES encoding:NSUTF8StringEncoding error:nil]);
    host.preferences=[[AresPreferences alloc] initWithDefaults:ud];
    return host;
}
void AresInteractiveHostBackground(UIViewController *controller){
    if(![controller isKindOfClass:AresTestHostController.class])return;
    AresTestHostController *host=(id)controller;if(!host.interactive)return;
    host.backgrounded=YES;host.backgroundCount++;[host cancelFixtureVideo];[host releaseVisibility];[host updateLifecycle];
}
void AresInteractiveHostActive(UIViewController *controller){
    if(![controller isKindOfClass:AresTestHostController.class])return;
    AresTestHostController *host=(id)controller;if(!host.interactive)return;
    host.backgrounded=NO;host.activationCount++;
    if(host.isViewLoaded && !host.exportPending)[host refresh];[host updateLifecycle];
}
static void Tap(AresTestHostController *host,NSString *key){
    UIButton *button=host.buttons[key];assert(button && button.enabled);[button sendActionsForControlEvents:UIControlEventTouchUpInside];
}
static void Toggle(AresTestHostController *host,NSString *key,BOOL value){
    UISwitch *toggle=host.switches[key];assert(toggle);[toggle setOn:value animated:NO];[toggle sendActionsForControlEvents:UIControlEventValueChanged];
    assert([host.preferences.visualFeatures containsObject:key]==value);
}
static NSArray *PostIDs(NSArray<AresFixturePost *> *posts){return [posts valueForKey:@"identifier"];}
NSDictionary *RunExtendedTestHost(UIViewController *parent,NSString *launchID){
    assert(NSThread.isMainThread && parent.viewIfLoaded.window && !AresVerifiedHost());
    NSString *suite=[@"org.aresvk.fixture.extended." stringByAppendingString:launchID];
    NSUserDefaults *ud=[[NSUserDefaults alloc] initWithSuiteName:suite];assert(ud);
    AresTestHostController *host=[AresTestHostController new];host.preferences=[[AresPreferences alloc] initWithDefaults:ud];
    [parent addChildViewController:host];host.view.frame=parent.view.bounds;host.view.autoresizingMask=UIViewAutoresizingFlexibleWidth|UIViewAutoresizingFlexibleHeight;
    [parent.view addSubview:host.view];[host didMoveToParentViewController:parent];assert(host.view.window);
    AresFixturePhase(@"extended.feed");NSArray *original=PostIDs(host.posts);
    assert([PostIDs(host.visiblePosts) isEqual:original]);
    host.feedMask=ARES_FEED_FRIENDS|ARES_FEED_ADS|ARES_FEED_CLIPS|ARES_FEED_VIDEOS;[host refresh];
    assert(([PostIDs(host.visiblePosts) isEqual:@[@"p1",@"p6"]]));
    assert([PostIDs(host.posts) isEqual:original]);
    // Source identity and all-hidden/mixed pages are preserved by production projection.
    NSArray *allHidden=@[host.posts[1],host.posts[2]];
    uint32_t (^classify)(id)=^uint32_t(id item){AresFixturePost *p=item;return AresFeedClassMask(p.nativeType.UTF8String);};
    assert(AresProjectFeedPage(allHidden,AresFixturePost.class,host.feedMask,classify)==allHidden);
    NSArray *mixed=@[host.posts[1],[AresFixtureForeignPost new]];
    assert(AresProjectFeedPage(mixed,AresFixturePost.class,host.feedMask,classify)==mixed);
    AresFixturePhase(@"extended.copy");Toggle(host,@"FeedCopy",YES);Tap(host,@"row.p1");assert([host.copiedText isEqual:@"Обычная публикация"]);
    Toggle(host,@"FeedCopy",NO);Tap(host,@"row.p1");assert(!host.copiedText);
    AresFixturePhase(@"extended.messages");Tap(host,@"nav.messages");Toggle(host,@"HidePeerBanner",YES);Toggle(host,@"NoCallButton",YES);
    assert(host.promo.hidden && !host.warning.hidden && host.audioCall.hidden && !host.videoCall.hidden);
    UIView *oldPromo=host.promo;UIBarButtonItem *oldCall=host.audioCall;
    AresFixturePhase(@"extended.stories");Tap(host,@"nav.stories");assert(!oldPromo.hidden && !oldCall.hidden);
    Tap(host,@"row.s1");Tap(host,@"row.s2");
    AresFixturePhase(@"extended.profiles");Tap(host,@"nav.profiles");Toggle(host,@"ShowPlatform",YES);
    NSUInteger platformLabels=0;
    for(UIView *view in host.content.arrangedSubviews)if([view.accessibilityIdentifier hasPrefix:@"platform."]){platformLabels++;assert([view.accessibilityIdentifier isEqual:@"platform.101"]);}
    assert(platformLabels==1);
    AresFixturePhase(@"extended.music_video");Tap(host,@"nav.music");Tap(host,@"row.a1");Tap(host,@"row.a2");
    Tap(host,@"nav.video");Tap(host,@"row.v1");Tap(host,@"row.v2");
    assert(host.ordinaryActions==4 && host.blockedActions==4);
    // Repeated navigation with several independent settings active.
    AresFixturePhase(@"extended.navigation");for(unsigned i=0;i<20;i++){
        Tap(host,@"nav.messages");assert(host.promo.hidden && !host.warning.hidden && host.audioCall.hidden);
        UIView *promo=host.promo;UIBarButtonItem *call=host.audioCall;
        Tap(host,@"nav.feed");assert(!promo.hidden && !call.hidden && host.visiblePosts.count==2);
    }
    assert(host.preferences.visualFeatures.count==3);
    AresFixturePhase(@"extended.reset");NSData *saved=[host.preferences exportJSON:nil];assert(saved.length);
    [host.preferences reset];assert(host.preferences.visualFeatures.count==0);
    assert([host.preferences applyJSONData:saved error:nil] && host.preferences.visualFeatures.count==3);
    [host.preferences reset];host.feedMask=0;[host refresh];assert([PostIDs(host.visiblePosts) isEqual:original]);
    [host releaseVisibility];[host willMoveToParentViewController:nil];[host.view removeFromSuperview];[host removeFromParentViewController];
    [ud removePersistentDomainForName:suite];
    assert(!AresVerifiedHost());
    return @{@"scope":@"synthetic UIKit screens; shared production policies; NOT native Hvosty adapters",
        @"screens":@[@"feed",@"messages",@"stories",@"profiles",@"music",@"video"],
        @"navigation_cycles":@20,@"allowed_actions":@(host.ordinaryActions),@"denied_actions":@(host.blockedActions),
        @"source_preserved":@YES,@"settings_roundtrip":@YES,@"host_guard_intact":@YES};
}
