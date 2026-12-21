#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#import "AresCore.h"
#import "AresRuntime.h"
#import "AresPreferences.h"
#import "AresDocumentPicker.h"
#import "AresLinks.h"
#import "AresHost.h"
#import "AresHostBrand.h"
#import "AresHostProbe.h"
#import "AresCategories.h"
#import "AresTranslationBridge.h"
#import <SafariServices/SafariServices.h>
#include <stdio.h>

typedef struct { __unsafe_unretained NSString *key; __unsafe_unretained NSString *group; __unsafe_unretained NSString *title; AresStatus status; } AresEntry;
static const AresEntry catalog[]={
#include "FeatureCatalog.inc"
};
static const NSUInteger catalogCount=sizeof(catalog)/sizeof(catalog[0]);
static NSString *Reason(AresStatus s) { return [NSString stringWithUTF8String:AresReason(s)]; }
static BOOL IsCall(NSUInteger i){return [catalog[i].key isEqualToString:@"AudCallConfirmation"] || [catalog[i].key isEqualToString:@"VidCallConfirmation"];}
static BOOL VideoCall(NSUInteger i){return [catalog[i].key isEqualToString:@"VidCallConfirmation"];}
static BOOL IsVisibility(NSUInteger i){return [catalog[i].key isEqualToString:@"HideChatBanner"] || [catalog[i].key isEqualToString:@"NoDiscoverStories"];}
static BOOL IsPlayerGesture(NSUInteger i){return [catalog[i].key isEqualToString:@"PauseGesture"];}
static BOOL IsCallButton(NSUInteger i){return [catalog[i].key isEqualToString:@"NoCallButton"] || [catalog[i].key isEqualToString:@"NoVideoCallButton"];}
static BOOL VideoButton(NSUInteger i){return [catalog[i].key isEqualToString:@"NoVideoCallButton"];}
static BOOL IsStoryVisibility(NSUInteger i){return [catalog[i].key isEqualToString:@"FeedNoStoryBanner"] || [catalog[i].key isEqualToString:@"NoCreateStory"];}
static BOOL IsMusicButton(NSUInteger i){return [catalog[i].key isEqualToString:@"DownloadViaChips"];}
static BOOL IsVoiceDownload(NSUInteger i){return [catalog[i].key isEqualToString:@"DownloadVoice"];}
static BOOL IsScreenshotPrivacy(NSUInteger i){return [catalog[i].key isEqualToString:@"NoSsDetection"];}
static BOOL IsMusicDownload(NSUInteger i){return [catalog[i].key isEqualToString:@"MusicDownload"];}
static BOOL IsHostLinks(NSUInteger i){return [catalog[i].key isEqualToString:@"AddCbAction"] || [catalog[i].key isEqualToString:@"SafariRedirect"] || [catalog[i].key isEqualToString:@"AutoCheckCb"];}
static BOOL IsHostControls(NSUInteger i){return [catalog[i].key isEqualToString:@"NoTyping"] || [catalog[i].key isEqualToString:@"DisableSwipeToCam"] || [catalog[i].key isEqualToString:@"HidePeerBanner"];}
static BOOL IsBackgroundSupport(NSUInteger i){return [catalog[i].key isEqualToString:@"BackgroundSupport"];}
static BOOL IsAutoCache(NSUInteger i){return [catalog[i].key isEqualToString:@"AutoClearCache"];}
static BOOL IsClearCache(NSUInteger i){return [catalog[i].key isEqualToString:@"ClearCache"];}
static BOOL IsHostLists(NSUInteger i){return AresHostListFeature(catalog[i].key);}
static BOOL IsHostFeed(NSUInteger i){return AresHostFeedFeature(catalog[i].key);}
static BOOL IsHostProfile(NSUInteger i){return AresHostProfileFeature(catalog[i].key);}
static BOOL IsHostExtras(NSUInteger i){return AresHostExtrasFeature(catalog[i].key);}
static BOOL IsHostTabSetting(NSUInteger i){return AresHostTabSetting(catalog[i].key);}
static BOOL IsWidgets(NSUInteger i){return [catalog[i].key isEqualToString:@"HideWidgets"];}
static BOOL IsTracking(NSUInteger i){return [catalog[i].key isEqualToString:@"DisableTracking"];}
static BOOL IsSendGraffiti(NSUInteger i){return [catalog[i].key isEqualToString:@"SendGraffiti"];}
static BOOL IsGraffiti(NSUInteger i){return [catalog[i].key isEqualToString:@"EcoGraffities"];}
static BOOL IsPhotoExport(NSUInteger i){return [catalog[i].key isEqualToString:@"FeedDownload"];}
static BOOL IsNativeProgress(NSUInteger i){return [catalog[i].key isEqualToString:@"NativeProgress"];}
static BOOL IsHostVideoExport(NSUInteger i){return AresHostVideoExportFeature(catalog[i].key);}
static BOOL IsPollResults(NSUInteger i){return [catalog[i].key isEqualToString:@"ShowPollAnswers"];}
static BOOL IsBrandEditor(NSUInteger i){return [catalog[i].key isEqualToString:@"ModifyNotch"];}
static BOOL IsStoryExport(NSUInteger i){return [catalog[i].key isEqualToString:@"DownloadStories"];}
static BOOL IsToggle(NSUInteger i){return IsScreenshotPrivacy(i)||IsVoiceDownload(i)||IsHostVideoExport(i)||IsCall(i)||IsVisibility(i)||IsPlayerGesture(i)||IsCallButton(i)||IsStoryVisibility(i)||IsMusicDownload(i)||IsMusicButton(i)||IsHostLinks(i)||IsHostControls(i)||IsBackgroundSupport(i)||IsAutoCache(i)||IsHostLists(i)||IsHostFeed(i)||IsHostProfile(i)||IsHostExtras(i)||IsWidgets(i)||IsTracking(i)||IsGraffiti(i)||IsPhotoExport(i)||IsStoryExport(i)||IsPollResults(i)||IsNativeProgress(i)||IsSendGraffiti(i);}
static BOOL IsTranslationLanguage(NSUInteger i){return [catalog[i].key isEqualToString:@"LanguageHeader"];}
static NSString *PartialScope(NSUInteger i){
    if(IsScreenshotPrivacy(i))return @"Исходящее уведомление о скриншоте · до перезапуска · тест";
    if(IsVoiceDownload(i))return @"Свои исходящие голосовые → «Файлы» · тест";
    if(IsHostVideoExport(i))return @"Разрешённый прямой MP4 в штатном плеере · тест";
    if(IsBrandEditor(i))return @"Штатная надпись в заголовке ленты · тест";
    if(IsNativeProgress(i))return @"Процент на штатном индикаторе плеера · тест";
    if(IsPollResults(i))return @"Опубликованные результаты закрытого опроса · тест";
    if(IsStoryExport(i))return @"Доступная статическая история · тест";
    if(IsPhotoExport(i))return @"Доступное загруженное фото · тест";
    if(IsSendGraffiti(i))return @"Фото в штатном предпросмотре граффити · тест";
    if(IsGraffiti(i))return @"Уменьшение больших граффити · тест";
    if(IsTranslationLanguage(i))return AresPreferredTranslationLanguageTitle();
    if(IsTracking(i))return @"Аналитика выбора/копирования текста · тест";
    if(IsWidgets(i))return @"Виджеты штатного экрана Сервисов · тест";
    if(IsHostTabSetting(i))return [catalog[i].key isEqualToString:@"StartupTab"]?@"При следующем запуске · тест":[catalog[i].key isEqualToString:@"ActiveTabs"]?@"Штатные вкладки · тест":@"Текст штатного бейджа · тест";
    if(IsHostExtras(i))return [catalog[i].key isEqualToString:@"FeedTranslate"]?@"Системный перевод текста · тест":[catalog[i].key isEqualToString:@"FeedPostAsImage"]?@"Видимая запись в галерею · тест":[catalog[i].key isEqualToString:@"FeedCopy"]?@"Долгое нажатие текста · тест":[catalog[i].key isEqualToString:@"RedesignedTabs"]?@"Штатный флаг дизайна · тест":@"Кнопка помощника в «Сервисах» · тест";
    if(IsHostProfile(i))return @"Контекстное меню аватара · тест";
    if(IsHostFeed(i))return [catalog[i].key isEqualToString:@"FeedNoCreators"]?@"Подтверждённый блок авторов · тест":@"Новые элементы ленты · тест";
    if(IsHostLists(i))return @"Видимость штатного элемента · тест";
    if(IsAutoCache(i) || IsClearCache(i))return @"Общий сетевой кеш · тест";
    if(IsBackgroundSupport(i))return @"Фоновое время iOS для музыки · тест";
    if(IsHostControls(i))return [catalog[i].key isEqualToString:@"NoTyping"]?@"Отправка статуса набора · тест":[catalog[i].key isEqualToString:@"DisableSwipeToCam"]?@"Только жест камеры · тест":@"Промобаннер сообщений · тест";
    if(IsCall(i))return @"Диалоги и приглашения · тест";
    if(IsPlayerGesture(i))return @"Медиабраузер · тест";
    if(IsCallButton(i))return @"Штатные кнопки чата · тест";
    if(IsStoryVisibility(i))return @"Видимость штатного элемента · тест";
    if(IsMusicButton(i))return @"Штатная кнопка · прямые аудиофайлы · тест";
    if(IsMusicDownload(i))return @"Прямые аудиофайлы · тест";
    if(IsHostLinks(i))return [catalog[i].key isEqualToString:@"AddCbAction"]?@"Контекстное меню вкладок · тест":[catalog[i].key isEqualToString:@"AutoCheckCb"]?@"Проверка при запуске · с подтверждением":@"Системный браузер · тест";
    if([catalog[i].key isEqualToString:@"HideChatBanner"])return @"Только промопредложения · тест";
    if([catalog[i].key isEqualToString:@"NoDiscoverStories"])return @"Видимость блока · тест";
    return nil;
}
static BOOL IsContextEntry(NSUInteger i){
    static NSSet<NSString *> *keys;static dispatch_once_t once;
    dispatch_once(&once,^{keys=[NSSet setWithArray:@[
#include "AresContextEntries.inc"
    ]];});return [keys containsObject:catalog[i].key];
}
static AresStatus Status(NSUInteger i){if(IsScreenshotPrivacy(i))return AresScreenshotPrivacyStatus();if(IsVoiceDownload(i))return AresVoiceDownloadStatus();if(IsHostVideoExport(i))return AresHostVideoExportStatus(catalog[i].key);return IsSendGraffiti(i)?AresSendGraffitiStatus():IsBrandEditor(i)?AresHostBrandStatus():IsNativeProgress(i)?AresNativeVideoProgressStatus():IsPollResults(i)?AresPollResultsStatus():IsStoryExport(i)?AresStoryExportStatus():IsPhotoExport(i)?AresPhotoExportStatus():IsGraffiti(i)?AresGraffitiStatus():IsTranslationLanguage(i)?(AresVerifiedHost()?(AresTranslationLanguageAvailable()?ARES_READY:ARES_INIT_FAILED):ARES_HOST_CHANGED):IsTracking(i)?AresTrackingStatus():IsWidgets(i)?AresWidgetsStatus():IsHostTabSetting(i)?AresHostTabStatus(catalog[i].key):IsHostExtras(i)?AresHostExtrasStatus(catalog[i].key):IsHostProfile(i)?AresHostProfileStatus(catalog[i].key):IsHostFeed(i)?AresHostFeedStatus(catalog[i].key):IsHostLists(i)?AresHostListsStatus(catalog[i].key):(IsAutoCache(i)||IsClearCache(i))?AresHostCacheStatus():IsBackgroundSupport(i)?AresBackgroundSupportStatus():IsMusicButton(i)?AresMusicButtonStatus():IsHostControls(i)?AresHostControlsStatus(catalog[i].key):IsHostLinks(i)?AresHostLinksStatus(catalog[i].key):IsMusicDownload(i)?AresMusicDownloadStatus():IsStoryVisibility(i)?AresStoryVisibilityStatus(catalog[i].key):IsCallButton(i)?AresCallButtonStatus(VideoButton(i)):IsCall(i)?AresCallStatusForVideo(VideoCall(i)):IsVisibility(i)?AresVisibilityStatus(catalog[i].key):IsPlayerGesture(i)?AresPlayerGestureStatus():catalog[i].status;}
static BOOL Enabled(NSUInteger i){if(IsScreenshotPrivacy(i))return AresScreenshotPrivacyEnabled();if(IsVoiceDownload(i))return AresVoiceDownloadEnabled();if(IsHostVideoExport(i))return AresHostVideoExportEnabled(catalog[i].key);return IsSendGraffiti(i)?AresSendGraffitiEnabled():IsNativeProgress(i)?AresNativeVideoProgressEnabled():IsPollResults(i)?AresPollResultsEnabled():IsStoryExport(i)?AresStoryExportEnabled():IsPhotoExport(i)?AresPhotoExportEnabled():IsGraffiti(i)?AresGraffitiEnabled():IsTracking(i)?AresTrackingEnabled():IsWidgets(i)?AresWidgetsEnabled():IsHostExtras(i)?AresHostExtrasEnabled(catalog[i].key):IsHostProfile(i)?AresHostProfileEnabled(catalog[i].key):IsHostFeed(i)?AresHostFeedEnabled(catalog[i].key):IsHostLists(i)?AresHostListsEnabled(catalog[i].key):IsAutoCache(i)?AresAutoCacheEnabled():IsBackgroundSupport(i)?AresBackgroundSupportEnabled():IsMusicButton(i)?AresMusicButtonEnabled():IsHostControls(i)?AresHostControlsEnabled(catalog[i].key):IsHostLinks(i)?AresHostLinksEnabled(catalog[i].key):IsMusicDownload(i)?AresMusicDownloadEnabled():IsStoryVisibility(i)?AresStoryVisibilityEnabled(catalog[i].key):IsCallButton(i)?AresCallButtonEnabled(VideoButton(i)):IsCall(i)?AresCallEnabled(VideoCall(i)):IsVisibility(i)?AresVisibilityEnabled(catalog[i].key):IsPlayerGesture(i)?AresPlayerGestureEnabled():NO;}
static AresState Request(NSUInteger i,BOOL on){if(IsScreenshotPrivacy(i))return AresRequestScreenshotPrivacy(on);if(IsVoiceDownload(i))return AresRequestVoiceDownload(on);if(IsHostVideoExport(i))return AresRequestHostVideoExport(catalog[i].key,on);return IsSendGraffiti(i)?AresRequestSendGraffiti(on):IsNativeProgress(i)?AresRequestNativeVideoProgress(on):IsPollResults(i)?AresRequestPollResults(on):IsStoryExport(i)?AresRequestStoryExport(on):IsPhotoExport(i)?AresRequestPhotoExport(on):IsGraffiti(i)?AresRequestGraffiti(on):IsTracking(i)?AresRequestTracking(on):IsWidgets(i)?AresRequestWidgets(on):IsHostExtras(i)?AresRequestHostExtras(catalog[i].key,on):IsHostProfile(i)?AresRequestHostProfile(catalog[i].key,on):IsHostFeed(i)?AresRequestHostFeed(catalog[i].key,on):IsHostLists(i)?AresRequestHostLists(catalog[i].key,on):IsAutoCache(i)?AresRequestAutoCache(on):IsBackgroundSupport(i)?AresRequestBackgroundSupport(on):IsMusicButton(i)?AresRequestMusicButton(on):IsHostControls(i)?AresRequestHostControls(catalog[i].key,on):IsHostLinks(i)?AresRequestHostLinks(catalog[i].key,on):IsMusicDownload(i)?AresRequestMusicDownload(on):IsStoryVisibility(i)?AresRequestStoryVisibility(catalog[i].key,on):IsCallButton(i)?AresRequestCallButton(VideoButton(i),on):IsCall(i)?AresRequestCall(VideoCall(i),on):IsVisibility(i)?AresRequestVisibility(catalog[i].key,on):IsPlayerGesture(i)?AresRequestPlayerGesture(on):AresRequest(Status(i),on);}
static BOOL PersistedVisual(NSUInteger i){
    return [AresPersistedVisualFeatureKeys() containsObject:catalog[i].key];
}
static AresState RequestAndStore(NSUInteger i,BOOL on){
    AresStatus status=Status(i);
    if(status!=ARES_READY)return AresRequest(status,on);
    AresState result=Request(i,on);
    if(PersistedVisual(i) && (!on || result.enabled)){
        AresPreferences *prefs=[[AresPreferences alloc] initWithDefaults:NSUserDefaults.standardUserDefaults];
        [prefs setVisualFeature:catalog[i].key enabled:on && result.enabled];
    }
    return result;
}
static BOOL visualPreferencesPending=YES;
static void ReconcileVisualPreferences(void){
    if(!NSThread.isMainThread || !AresVerifiedHost())return;
    visualPreferencesPending=UIApplication.sharedApplication.applicationState!=UIApplicationStateActive;
    if(visualPreferencesPending)return;
    AresPreferences *prefs=[[AresPreferences alloc] initWithDefaults:NSUserDefaults.standardUserDefaults];
    NSSet *wanted=prefs.visualFeatures;
    for(NSUInteger i=0;i<catalogCount;i++){
        if(!PersistedVisual(i) || !IsToggle(i))continue;
        BOOL enable=[wanted containsObject:catalog[i].key];
        // An unavailable saved preference remains recorded, but never appears on
        // or claims success until its native adapter passes the current guard.
        if(Enabled(i)!=enable)Request(i,enable);
    }
}
@interface AresPanel : UITableViewController
@property(nonatomic,strong) NSArray<NSString *> *groups;
@property(nonatomic,strong) NSArray<NSArray<NSNumber *> *> *rows;
@property(nonatomic,strong) NSURL *temporaryDirectory;
@property(nonatomic) BOOL exporting;
@property(nonatomic,strong) AresPreferences *preferences;
@property(nonatomic,copy) NSString *selectedGroup;
@property(nonatomic) BOOL importingPreferences;
@property(nonatomic) NSUInteger documentEpoch;
@property(nonatomic) BOOL modalRoot;
@property(nonatomic,strong) UIColor *hostTint;
@end
@implementation AresPanel
- (void)viewDidLoad {
    [super viewDidLoad];self.title=self.selectedGroup?:@"AresVK";
    self.preferences=[[AresPreferences alloc] initWithDefaults:NSUserDefaults.standardUserDefaults];
    if(self.hostTint)self.view.tintColor=self.hostTint;
    self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    if(self.modalRoot)self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closePanel)];
    self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=50;
    [self rebuildRows];
}
- (void)viewWillAppear:(BOOL)animated {[super viewWillAppear:animated];[self rebuildRows];}
- (void)rebuildRows {
    if(!self.selectedGroup){self.groups=AresCategories();self.rows=@[];[self.tableView reloadData];return;}
    BOOL show=[self.preferences.snapshot[@"showUnavailable"] boolValue];
    NSArray<NSString *> *sections=AresSections(self.selectedGroup);
    NSMutableDictionary *map=[NSMutableDictionary dictionary];
    for(NSUInteger i=0;i<catalogCount;i++){
        NSString *group=catalog[i].group;
        if(![sections containsObject:group] || IsContextEntry(i))continue;
        if(!show && Status(i)!=ARES_READY)continue;
        if(!map[group])map[group]=[NSMutableArray array];
        [map[group] addObject:@(i)];
    }
    NSMutableArray *groups=[NSMutableArray array];NSMutableArray *rows=[NSMutableArray array];
    for(NSString *g in sections){
        if([map[g] count]){[groups addObject:g];[rows addObject:map[g]];}
    }
    self.groups=groups;self.rows=rows;[self.tableView reloadData];
}
- (BOOL)hasViewOption {return [self.selectedGroup isEqualToString:@"Общие"];}
- (void)changeViewOption:(UISwitch *)sw {
    if(self.exporting){sw.on=[self.preferences.snapshot[@"showUnavailable"] boolValue];return;}
    [self.preferences setShowUnavailable:sw.on];[self rebuildRows];
}
- (void)closePanel {if(!self.exporting)[self dismissViewControllerAnimated:YES completion:nil];}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t {return self.selectedGroup?self.groups.count+([self hasViewOption]?1:0):1;}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    if(!self.selectedGroup)return self.groups.count;
    if([self hasViewOption] && s==(NSInteger)self.groups.count)return 1;
    return self.rows[s].count;
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    if(!self.selectedGroup || s>=(NSInteger)self.groups.count || AresSections(self.selectedGroup).count==1)return nil;
    return self.groups[s];
}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
    if(!self.selectedGroup)return @"AresVK 0.4";
    if([self.selectedGroup isEqualToString:@"Сообщения"] && s==(NSInteger)self.groups.count-1)return @"Экспериментальные адаптеры звонков действуют до перезапуска приложения.";
    if([self.selectedGroup isEqualToString:@"Приватность"] && s==(NSInteger)self.groups.count-1)return @"Скрытие уведомления о скриншоте требует проверки с собеседником на iPhone. Переключатель действует до перезапуска приложения.";
    return nil;
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    if(!self.selectedGroup){
        UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"ares.group"];
        if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ares.group"];
        cell.textLabel.text=self.groups[p.row];cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        cell.textLabel.adjustsFontForContentSizeCategory=YES;cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;return cell;
    }
    if([self hasViewOption] && p.section==(NSInteger)self.groups.count){
        UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        cell.textLabel.text=@"Показывать недоступные функции";cell.textLabel.numberOfLines=0;cell.selectionStyle=UITableViewCellSelectionStyleNone;
        UISwitch *sw=[UISwitch new];sw.on=[self.preferences.snapshot[@"showUnavailable"] boolValue];
        sw.accessibilityLabel=cell.textLabel.text;
        [sw addTarget:self action:@selector(changeViewOption:) forControlEvents:UIControlEventValueChanged];cell.accessoryView=sw;return cell;
    }
    NSUInteger i=self.rows[p.section][p.row].unsignedIntegerValue;
    UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"ares"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ares"];
    AresStatus s=Status(i);cell.textLabel.text=catalog[i].title;cell.textLabel.numberOfLines=0;
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];cell.textLabel.adjustsFontForContentSizeCategory=YES;
    cell.detailTextLabel.text=s==ARES_READY?PartialScope(i):Reason(s);
    cell.detailTextLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];cell.detailTextLabel.adjustsFontForContentSizeCategory=YES;
    cell.detailTextLabel.numberOfLines=0;cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    cell.accessoryView=nil;cell.accessoryType=UITableViewCellAccessoryNone;
    cell.selectionStyle=s==ARES_READY?UITableViewCellSelectionStyleDefault:UITableViewCellSelectionStyleNone;
    if(s!=ARES_READY)return cell;
    if(IsToggle(i)){
        cell.selectionStyle=UITableViewCellSelectionStyleNone;
        UISwitch *sw=[UISwitch new];sw.on=Enabled(i);sw.tag=(NSInteger)i;
        sw.accessibilityLabel=catalog[i].title;
        if(self.hostTint)sw.onTintColor=self.hostTint;
        [sw addTarget:self action:@selector(requestSwitch:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView=sw;
    }else{
        cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}
- (void)alert:(NSString *)title text:(NSString *)text {
    if(!self.viewIfLoaded.window || self.presentedViewController || self.isBeingDismissed ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:text preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)requestSwitch:(UISwitch *)sw {
    if(!self.isViewLoaded || ![sw isDescendantOfView:self.tableView])return;
    if(sw.tag<0 || (NSUInteger)sw.tag>=catalogCount) {sw.on=NO; return;}
    NSUInteger i=(NSUInteger)sw.tag;
    if(!IsToggle(i))return;
    if(self.exporting){sw.on=Enabled(i);return;}
    AresState result=RequestAndStore(i,sw.on);
    [sw setOn:result.enabled && result.status==ARES_READY animated:YES];
    if(result.status!=ARES_READY || IsMusicButton(i) || IsMusicDownload(i))[self rebuildRows];
    if(result.status!=ARES_READY)[self alert:@"Функция недоступна" text:Reason(result.status)];
}
- (NSIndexPath *)tableView:(UITableView *)t willSelectRowAtIndexPath:(NSIndexPath *)p {
    if(self.exporting)return nil;
    if(!self.selectedGroup)return (NSUInteger)p.row<self.groups.count?p:nil;
    if((NSUInteger)p.section>=self.rows.count || (NSUInteger)p.row>=self.rows[p.section].count)return nil;
    NSUInteger i=self.rows[p.section][p.row].unsignedIntegerValue;
    return !IsToggle(i) && Status(i)==ARES_READY?p:nil;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES];
    if(self.exporting)return;
    if(!self.selectedGroup){
        if((NSUInteger)p.row>=self.groups.count)return;
        AresPanel *child=[[AresPanel alloc] initWithStyle:UITableViewStyleInsetGrouped];child.selectedGroup=self.groups[p.row];child.hostTint=self.hostTint;[self.navigationController pushViewController:child animated:YES];return;
    }
    if((NSUInteger)p.section>=self.rows.count || (NSUInteger)p.row>=self.rows[p.section].count)return;
    NSUInteger i=self.rows[p.section][p.row].unsignedIntegerValue;
    AresStatus status=Status(i);
    if(status!=ARES_READY){[self rebuildRows];[self alert:@"Функция недоступна" text:Reason(status)];return;}
    if(IsToggle(i))return;
    if([catalog[i].key isEqualToString:@"LocalDiagnostics"]) {
        [self alert:@"Диагностика" text:[NSString stringWithFormat:@"AresVK 0.4\nВК: %@ (%@)\nЦелевая сборка: %@\nUUID: %@\nАдаптер входа из настроек: %@\nАудиозвонки: %@\nВидеозвонки: %@\nПромобаннер: %@\nИстории «Интересное»: %@\nПауза двумя пальцами: %@\nСкрытие аудиокнопки: %@\nСкрытие видеокнопки: %@\nБаннер историй: %@\nСоздание историй: %@\nЗагрузка музыки: %@\nСтатус набора: %@\nЖест камеры: %@\nБаннер сообщений: %@\nУведомления о скриншоте: %@\nКнопка загрузки музыки: %@",NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"]?:@"?",NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"?",AresVerifiedHost()?@"совпадает":@"не проверена",AresHostUUID(),Reason(AresSettingsEntryStatus()),Reason(AresCallStatusForVideo(NO)),Reason(AresCallStatusForVideo(YES)),Reason(AresVisibilityStatus(@"HideChatBanner")),Reason(AresVisibilityStatus(@"NoDiscoverStories")),Reason(AresPlayerGestureStatus()),Reason(AresCallButtonStatus(NO)),Reason(AresCallButtonStatus(YES)),Reason(AresStoryVisibilityStatus(@"FeedNoStoryBanner")),Reason(AresStoryVisibilityStatus(@"NoCreateStory")),Reason(AresMusicDownloadStatus()),Reason(AresHostControlsStatus(@"NoTyping")),Reason(AresHostControlsStatus(@"DisableSwipeToCam")),Reason(AresHostControlsStatus(@"HidePeerBanner")),Reason(AresScreenshotPrivacyStatus()),Reason(AresMusicButtonStatus())]];
    } else if(IsHostTabSetting(i)) AresPresentHostTabSetting(catalog[i].key,self);
    else if(IsTranslationLanguage(i)) {UIViewController *picker=AresMakeLanguageSettingsController();if(picker && !self.presentedViewController){[self presentViewController:picker animated:YES completion:nil];}}
    else if(IsBrandEditor(i))AresPresentHostBrand(self);
    else if(IsClearCache(i)) [self confirmClearCache];
    else if([catalog[i].key isEqualToString:@"ExportPreferences"]) [self exportPreferences];
    else if([catalog[i].key isEqualToString:@"ImportPreferences"]) [self importPreferences];
    else if([catalog[i].key isEqualToString:@"ResetSettings"]) [self confirmReset];
    else if([catalog[i].key isEqualToString:@"OpenInAppSafari"]) [self openWebLink];
}
- (void)showCacheResult:(NSString *)message attempts:(NSUInteger)attempts {
    if(!self.viewIfLoaded.window)return;
    if(self.presentedViewController || self.transitionCoordinator){
        if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showCacheResult:message attempts:attempts-1];});
        return;
    }
    [self alert:@"Очистка кеша" text:message];
}
- (void)confirmClearCache {
    if(self.presentedViewController)return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Очистить сетевой кеш?" message:@"Будет очищён только общий сетевой кеш. Некоторые данные придётся загрузить заново. Сохранённые файлы и настройки не удаляются." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    __weak AresPanel *weak=self;
    [a addAction:[UIAlertAction actionWithTitle:@"Очистить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){
        BOOL started=AresClearHostResponseCache(^(NSString *message){[weak showCacheResult:message attempts:15];});
        if(!started)[weak showCacheResult:@"Очистка уже выполняется или недоступна." attempts:15];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)confirmReset {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Сбросить настройки AresVK?" message:@"Настройки ВК и данные аккаунта не изменятся." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Сбросить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){[self.preferences reset];AresResetHostFeatures();[self rebuildRows];}]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)openWebLink {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Открыть в Safari" message:@"Вставьте HTTPS-ссылку на VK." preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *t){t.placeholder=@"https://vk.com/…";t.keyboardType=UIKeyboardTypeURL;t.autocapitalizationType=UITextAutocapitalizationTypeNone;t.autocorrectionType=UITextAutocorrectionTypeNo;}];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert=a;
    [a addAction:[UIAlertAction actionWithTitle:@"Открыть" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
        NSURL *url=AresPublicVKURL(weakAlert.textFields.firstObject.text?:@"");
        [self presentLink:url attempts:12];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)presentLink:(NSURL *)url attempts:(NSUInteger)attempts {
    if(!self.view.window)return;
    if(self.presentedViewController){
        if(attempts==0)return;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self presentLink:url attempts:attempts-1];});return;
    }
    if(!url){[self alert:@"Не удалось открыть" text:@"Нужна корректная HTTPS-ссылка на VK."];return;}
    SFSafariViewController *s=[[SFSafariViewController alloc] initWithURL:url];
    [self presentViewController:s animated:YES completion:nil];
}
- (void)importPreferences {
    if(self.exporting || self.presentedViewController)return;
    self.exporting=YES;self.importingPreferences=YES;self.documentEpoch++;
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
    p.allowsMultipleSelection=NO;
    NSUInteger epoch=self.documentEpoch;
    __weak AresPanel *weak=self;
    AresPresentDocumentPicker(self,p,^(AresDocumentPickerResult result,NSArray<NSURL *> *urls){
        AresPanel *panel=weak;
        if(!panel || panel.documentEpoch!=epoch || !panel.importingPreferences)return;
        if(result==AresDocumentPicked && urls.count==1 && urls.firstObject.isFileURL){
            [panel applyPickedPreferences:urls.firstObject epoch:epoch];
            return;
        }
        [panel cleanup];
        if(result==AresDocumentUnavailable)
            [panel alert:@"Не удалось импортировать" text:@"Не удалось открыть «Файлы»."];
        else if(result==AresDocumentPicked)
            [panel importResult:NO epoch:panel.documentEpoch attempts:12];
    });
}
- (void)exportPreferences {
    if(self.exporting || self.presentedViewController)return;
    self.exporting=YES;self.documentEpoch++;
    NSData *data=[self.preferences exportJSON:nil];
    NSURL *dir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"AresVK-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
    NSURL *dst=[dir URLByAppendingPathComponent:@"AresVK-settings.json"];
    if(!data || ![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:@{NSFilePosixPermissions:@0700} error:nil]){
        [self cleanup];[self alert:@"Не удалось сохранить" text:@"Не удалось создать файл настроек."];return;
    }
    self.temporaryDirectory=dir;
    if(![data writeToURL:dst options:NSDataWritingAtomic error:nil]){
        [self cleanup];[self alert:@"Не удалось сохранить" text:@"Не удалось создать файл настроек."];return;
    }
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForExportingURLs:@[dst] asCopy:YES];
    NSUInteger epoch=self.documentEpoch;
    __weak AresPanel *weak=self;
    AresPresentDocumentPicker(self,p,^(AresDocumentPickerResult result,NSArray<NSURL *> *urls){
        AresPanel *panel=weak;
        if(!panel || panel.documentEpoch!=epoch || !panel.exporting)return;
        [panel cleanup];
        if(result==AresDocumentUnavailable)[panel alert:@"Не удалось сохранить" text:@"Не удалось открыть «Файлы»."];
    });
}
- (void)cleanup {
    if(self.temporaryDirectory) [[NSFileManager defaultManager] removeItemAtURL:self.temporaryDirectory error:nil];
    self.documentEpoch++;
    self.temporaryDirectory=nil; self.exporting=NO; self.importingPreferences=NO;
}
- (void)applyPickedPreferences:(NSURL *)input epoch:(NSUInteger)epoch {
    __weak AresPanel *weak=self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSData *data=AresReadPreferencesFile(input);
        dispatch_async(dispatch_get_main_queue(),^{
            AresPanel *panel=weak;
            if(!panel || panel.documentEpoch!=epoch || !panel.exporting || !panel.importingPreferences)return;
            if(!panel.viewIfLoaded.window || panel.isBeingDismissed || panel.isMovingFromParentViewController ||
               panel.navigationController.isBeingDismissed || (panel.navigationController && panel.navigationController.topViewController!=panel)){
                [panel cleanup];return;
            }
            BOOL ok=data && [panel.preferences applyJSONData:data error:nil];
            if(ok)ReconcileVisualPreferences();
            [panel cleanup];[panel rebuildRows];[panel importResult:ok epoch:panel.documentEpoch attempts:12];
        });
    });
}
- (void)importResult:(BOOL)ok epoch:(NSUInteger)epoch attempts:(NSUInteger)attempts {
    if(self.documentEpoch!=epoch || self.exporting || !self.viewIfLoaded.window ||
       UIApplication.sharedApplication.applicationState!=UIApplicationStateActive)return;
    if(self.presentedViewController){if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self importResult:ok epoch:epoch attempts:attempts-1];});return;}
    [self alert:ok?@"Готово":@"Не удалось импортировать" text:ok?@"Настройки интерфейса восстановлены. Недоступные адаптеры остаются выключенными; остальные параметры и разрешения не импортируются.":@"Неподдерживаемый файл настроек."];
}
- (void)dealloc { if(_temporaryDirectory) [NSFileManager.defaultManager removeItemAtURL:_temporaryDirectory error:nil]; }
@end

static void AresOpenPanel(UIViewController *p) {
    if(!p || p.presentedViewController || !p.viewIfLoaded.window || p.isBeingDismissed || [p isKindOfClass:UIAlertController.class] || p.transitionCoordinator)return;
    if([p isKindOfClass:AresPanel.class])return;
    UINavigationController *host=p.navigationController;
    if([p isKindOfClass:UINavigationController.class]){host=(UINavigationController *)p;p=host.topViewController;}
    if(!p || [p isKindOfClass:AresPanel.class] || p.presentedViewController)return;
    AresPanel *panel=[[AresPanel alloc] initWithStyle:UITableViewStyleInsetGrouped];panel.hostTint=p.view.tintColor;
    if(host && host.topViewController==p && !host.navigationBarHidden){
        [host pushViewController:panel animated:YES];return;
    }
    panel.modalRoot=YES;UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:panel];
    nav.navigationBar.prefersLargeTitles=NO;nav.view.tintColor=panel.hostTint;
    if(host){nav.navigationBar.standardAppearance=[host.navigationBar.standardAppearance copy];nav.navigationBar.scrollEdgeAppearance=[host.navigationBar.scrollEdgeAppearance copy];}
    nav.modalPresentationStyle=UIModalPresentationFullScreen;[p presentViewController:nav animated:YES completion:nil];
}
// The fallback gesture remains available if a host settings adapter cannot attach.
@interface AresEntryPoint : NSObject <UIGestureRecognizerDelegate>
@end
@implementation AresEntryPoint
- (void)attach {
    if(![NSThread isMainThread]) {dispatch_async(dispatch_get_main_queue(),^{[self attach];}); return;}
    if(!AresVerifiedHost()) return;
    for(UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if(![scene isKindOfClass:UIWindowScene.class] || scene.activationState!=UISceneActivationStateForegroundActive) continue;
        for(UIWindow *w in ((UIWindowScene *)scene).windows) {
            if(!w.isKeyWindow || !w.rootViewController) continue;
            static BOOL restoredTabs;
            if(UIApplication.sharedApplication.applicationState==UIApplicationStateActive){
                if(visualPreferencesPending)ReconcileVisualPreferences();
                if(!restoredTabs){restoredTabs=YES;AresRestoreHostTabsIfReady();}
            }
            static char installed; if(objc_getAssociatedObject(w,&installed)) continue;
            UILongPressGestureRecognizer *g=[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(open:)]; g.numberOfTouchesRequired=2; g.minimumPressDuration=1.2; g.cancelsTouchesInView=NO; g.delegate=self; [w addGestureRecognizer:g]; objc_setAssociatedObject(w,&installed,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {return YES;}
- (void)open:(UILongPressGestureRecognizer *)g {
    if(g.state!=UIGestureRecognizerStateBegan) return;
    if(![g.view isKindOfClass:UIWindow.class])return;
    UIWindow *w=(UIWindow *)g.view; UIViewController *p=AresVisiblePresenter();
    if(!p || p.viewIfLoaded.window!=w || !w.isKeyWindow) return;
    AresOpenPanel(p);
}
@end
static void AresStartupEvent(BOOL diagnostic,const char *phase){
    if(diagnostic)fprintf(stderr,"AresVK startup: %s\n",phase);
}
__attribute__((constructor)) static void AresStart(void) {
    dispatch_async(dispatch_get_main_queue(),^{
        BOOL diagnostic=[NSProcessInfo.processInfo.arguments containsObject:@"--ares-diagnose-startup"] &&
            [NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.hvosty.app"];
        AresStartupEvent(diagnostic,"library initialized on main queue");
        if(!AresVerifiedHost()){
            AresStartupEvent(diagnostic,"host guard rejected bundle, version, build or UUID");
            return;
        }
        AresStartupEvent(diagnostic,"host guard passed");
        static AresEntryPoint *entry; entry=[AresEntryPoint new];
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[entry attach];}];
        [NSNotificationCenter.defaultCenter addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[entry attach];}];
        AresStatus settings=AresInstallSettingsEntry(^(UIViewController *p){AresOpenPanel(p);});
        if(diagnostic)fprintf(stderr,"AresVK startup: settings entry status %d\n",(int)settings);
        AresStartupEvent(diagnostic,"restoring local preferences");
        AresRestoreHostTabSettings();
        AresRestoreHostBrand();
        AresInstallSharedTabContext();
        AresRunAutoCacheAtLaunch();
        AresRestoreAutoClipboardCheck();
        AresStartupEvent(diagnostic,"attaching to a foreground window if available");
        [entry attach];
        AresStartupEvent(diagnostic,"startup initialization completed");
    });
}
