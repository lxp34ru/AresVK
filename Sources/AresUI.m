#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#import "AresCore.h"
#import "AresRuntime.h"
#import "AresPreferences.h"
#import "AresLinks.h"
#import <SafariServices/SafariServices.h>

typedef struct { __unsafe_unretained NSString *key; __unsafe_unretained NSString *group; __unsafe_unretained NSString *title; AresStatus status; } AresEntry;
static const AresEntry catalog[]={
#include "FeatureCatalog.inc"
};
static const NSUInteger catalogCount=sizeof(catalog)/sizeof(catalog[0]);
static NSString *Reason(AresStatus s) { return [NSString stringWithUTF8String:AresReason(s)]; }
static AresStatus Status(NSUInteger i) {
    // Host-independent local utilities only. Host adapters must be separately reviewed.
    return catalog[i].status;
}
@interface AresPanel : UITableViewController <UIDocumentPickerDelegate,UISearchResultsUpdating>
@property(nonatomic,strong) NSArray<NSString *> *groups;
@property(nonatomic,strong) NSArray<NSArray<NSNumber *> *> *rows;
@property(nonatomic,strong) NSURL *temporaryDirectory;
@property(nonatomic,weak) UIDocumentPickerViewController *inputPicker;
@property(nonatomic,weak) UIDocumentPickerViewController *outputPicker;
@property(nonatomic) BOOL exporting;
@property(nonatomic,strong) AresPreferences *preferences;
@property(nonatomic,strong) UISearchController *searchController;
@property(nonatomic) BOOL importingPreferences;
@end
@implementation AresPanel
- (void)viewDidLoad {
    [super viewDidLoad]; self.title=@"AresVK";
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closePanel)];
    self.preferences=[[AresPreferences alloc] initWithDefaults:NSUserDefaults.standardUserDefaults];
    self.searchController=[[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.obscuresBackgroundDuringPresentation=NO;
    self.searchController.searchResultsUpdater=self;
    self.searchController.searchBar.placeholder=@"Поиск функций";
    self.navigationItem.searchController=self.searchController;
    self.navigationItem.hidesSearchBarWhenScrolling=NO;
    self.definesPresentationContext=YES;
    self.navigationItem.leftBarButtonItem=[[UIBarButtonItem alloc] initWithTitle:@"Вид" style:UIBarButtonItemStylePlain target:self action:@selector(toggleUnavailable)];
    [self rebuildRows];
    self.tableView.rowHeight=UITableViewAutomaticDimension; self.tableView.estimatedRowHeight=66;
    UILabel *header=[[UILabel alloc] initWithFrame:CGRectMake(0,0,320,78)]; header.text=@"AresVK 0.2 · разработка\nФункции включаются только после проверки."; header.numberOfLines=0; header.textAlignment=NSTextAlignmentCenter; header.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]; header.textColor=UIColor.secondaryLabelColor; self.tableView.tableHeaderView=header;
}
- (void)rebuildRows {
    NSString *query=[self.searchController.searchBar.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]?:@"";
    BOOL show=[self.preferences.snapshot[@"showUnavailable"] boolValue];
    NSMutableArray *groups=[NSMutableArray array];NSMutableDictionary *map=[NSMutableDictionary dictionary];
    for(NSUInteger i=0;i<catalogCount;i++){
        if(!show && Status(i)!=ARES_READY)continue;
        NSString *g=catalog[i].group;
        if(query.length && ![catalog[i].title localizedCaseInsensitiveContainsString:query] &&
           ![g localizedCaseInsensitiveContainsString:query] && ![catalog[i].key localizedCaseInsensitiveContainsString:query])continue;
        if(!map[g]){map[g]=[NSMutableArray array];[groups addObject:g];}
        [map[g] addObject:@(i)];
    }
    self.groups=groups;NSMutableArray *rows=[NSMutableArray array];
    for(NSString *g in groups)[rows addObject:map[g]];
    self.rows=rows;[self.tableView reloadData];
}
- (void)updateSearchResultsForSearchController:(UISearchController *)controller {[self rebuildRows];}
- (void)toggleUnavailable {
    BOOL show=![self.preferences.snapshot[@"showUnavailable"] boolValue];
    NSData *data=[NSJSONSerialization dataWithJSONObject:@{@"schema":@1,@"showUnavailable":@(show)} options:0 error:nil];
    if([self.preferences applyJSONData:data error:nil])[self rebuildRows];
}
- (void)closePanel { if (!self.exporting) [self dismissViewControllerAnimated:YES completion:nil]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return self.groups.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {return self.rows[s].count;}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {return self.groups[s];}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)p {
    NSUInteger i=self.rows[p.section][p.row].unsignedIntegerValue;
    UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"ares"];
    if(!cell) cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ares"];
    AresStatus s=Status(i); cell.textLabel.text=catalog[i].title; cell.textLabel.numberOfLines=0;
    cell.detailTextLabel.text=s==ARES_READY?@"Открыть":Reason(s); cell.detailTextLabel.numberOfLines=0;
    cell.detailTextLabel.textColor=s==ARES_READY?UIColor.systemBlueColor:UIColor.secondaryLabelColor;
    cell.accessoryView=nil; cell.accessoryType=UITableViewCellAccessoryNone;
    if(s==ARES_READY) cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    else {UISwitch *sw=[UISwitch new]; sw.on=NO; sw.tag=(NSInteger)i; [sw addTarget:self action:@selector(requestSwitch:) forControlEvents:UIControlEventValueChanged]; cell.accessoryView=sw; }
    return cell;
}
- (void)alert:(NSString *)title text:(NSString *)text {
    if(self.presentedViewController) return;
    UIAlertController *a=[UIAlertController alertControllerWithTitle:title message:text preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]]; [self presentViewController:a animated:YES completion:nil];
}
- (void)requestSwitch:(UISwitch *)sw {
    if(sw.tag<0 || (NSUInteger)sw.tag>=catalogCount) {sw.on=NO; return;}
    AresState result=AresRequest(Status((NSUInteger)sw.tag),sw.on); [sw setOn:result.enabled animated:YES];
    if(!result.enabled && result.status!=ARES_READY) [self alert:@"Не удалось включить" text:Reason(result.status)];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)p {
    [t deselectRowAtIndexPath:p animated:YES]; NSUInteger i=self.rows[p.section][p.row].unsignedIntegerValue;
    if(Status(i)!=ARES_READY){ [self alert:@"Не удалось включить" text:Reason(Status(i))]; return; }
    if([catalog[i].key isEqualToString:@"LocalDiagnostics"]) {
        [self alert:@"Диагностика" text:[NSString stringWithFormat:@"AresVK 0.2\nВК: %@ (%@)\nЦелевая сборка: %@\nАдаптеры VK пока не установлены.",NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"]?:@"?",NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"?",AresVerifiedHost()?@"совпадает":@"не проверена"]];
    } else if([catalog[i].key isEqualToString:@"LocalAudioExport"]) [self chooseLocalAudio];
    else if([catalog[i].key isEqualToString:@"ExportPreferences"]) [self exportPreferences];
    else if([catalog[i].key isEqualToString:@"ImportPreferences"]) [self importPreferences];
    else if([catalog[i].key isEqualToString:@"ResetSettings"]) [self confirmReset];
    else if([catalog[i].key isEqualToString:@"OpenInAppSafari"]) [self openWebLink];
}
- (void)confirmReset {
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Сбросить настройки AresVK?" message:@"Настройки ВК и данные аккаунта не изменятся." preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Сбросить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){[self.preferences reset];[self rebuildRows];}]];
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
    self.exporting=YES;self.importingPreferences=YES;
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
    p.allowsMultipleSelection=NO;p.delegate=self;self.inputPicker=p;
    [self presentViewController:p animated:YES completion:nil];
}
- (void)exportPreferences {
    if(self.exporting || self.presentedViewController)return;
    self.exporting=YES;
    NSData *data=[self.preferences exportJSON:nil];
    NSURL *dir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"AresVK-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
    NSURL *dst=[dir URLByAppendingPathComponent:@"AresVK-settings.json"];
    self.temporaryDirectory=dir;
    if(!data || ![NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:nil error:nil] || ![data writeToURL:dst options:NSDataWritingAtomic error:nil]){
        [self cleanup];[self alert:@"Не удалось сохранить" text:@"Не удалось создать файл настроек."];return;
    }
    [self presentExportWhenReady:dst attempts:12];
}
- (void)chooseLocalAudio {
    if(self.exporting || self.presentedViewController) return;
    self.exporting=YES;
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeAudio] asCopy:YES];
    p.allowsMultipleSelection=NO; p.delegate=self; self.inputPicker=p;
    [self presentViewController:p animated:YES completion:nil];
}
- (void)cleanup {
    if(self.temporaryDirectory) [[NSFileManager defaultManager] removeItemAtURL:self.temporaryDirectory error:nil];
    self.temporaryDirectory=nil; self.exporting=NO; self.importingPreferences=NO; self.inputPicker=nil; self.outputPicker=nil;
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {[self cleanup];}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if(controller==self.outputPicker){[self cleanup]; return;}
    if(controller!=self.inputPicker || urls.count!=1){[self cleanup];return;}
    NSURL *input=urls.firstObject; self.inputPicker=nil;
    if(self.importingPreferences){
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
            BOOL scoped=[input startAccessingSecurityScopedResource];NSNumber *size=nil,*regular=nil;
            BOOL valid=[input getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil] && regular.boolValue &&
              [input getResourceValue:&size forKey:NSURLFileSizeKey error:nil] && size.unsignedLongLongValue>0 && size.unsignedLongLongValue<=65536;
            NSData *d=valid?[NSData dataWithContentsOfURL:input options:NSDataReadingMappedIfSafe error:nil]:nil;
            if(scoped)[input stopAccessingSecurityScopedResource];
            dispatch_async(dispatch_get_main_queue(),^{
                BOOL ok=d && [self.preferences applyJSONData:d error:nil];[self cleanup];[self rebuildRows];
                [self importResult:ok attempts:12];
            });
        });return;
    }
    // Copy only user-selected, already local audio. No VK network request or decryption.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0), ^{
        BOOL scoped=[input startAccessingSecurityScopedResource];
        NSError *err=nil; NSNumber *regular=nil; NSNumber *bytes=nil; UTType *type=nil;
        BOOL ok=[input getResourceValue:&regular forKey:NSURLIsRegularFileKey error:&err] && regular.boolValue && [input getResourceValue:&bytes forKey:NSURLFileSizeKey error:&err] && bytes.unsignedLongLongValue>0 && [input getResourceValue:&type forKey:NSURLContentTypeKey error:&err] && [type conformsToType:UTTypeAudio];
        NSURL *dir=[NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:[@"AresVK-" stringByAppendingString:NSUUID.UUID.UUIDString]] isDirectory:YES];
        NSURL *dst=[dir URLByAppendingPathComponent:input.lastPathComponent isDirectory:NO];
        NSFileManager *fm=NSFileManager.defaultManager;
        if(ok) ok=[fm createDirectoryAtURL:dir withIntermediateDirectories:NO attributes:nil error:&err] && [fm copyItemAtURL:input toURL:dst error:&err];
        if(scoped) [input stopAccessingSecurityScopedResource];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.temporaryDirectory=dir;
            if(!ok){[self cleanup]; [self alert:@"Не удалось сохранить" text:@"Не удалось открыть выбранный аудиофайл."];return;}
            [self presentExportWhenReady:dst attempts:12];
        });
    });
}
- (void)importResult:(BOOL)ok attempts:(NSUInteger)attempts {
    if(!self.view.window)return;
    if(self.presentedViewController){if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self importResult:ok attempts:attempts-1];});return;}
    [self alert:ok?@"Готово":@"Не удалось импортировать" text:ok?@"Настройки AresVK восстановлены.":@"Неподдерживаемый файл настроек."];
}
- (void)presentExportWhenReady:(NSURL *)url attempts:(NSUInteger)attempts {
    if(!self.view.window || !self.exporting){[self cleanup];return;}
    if(self.presentedViewController){if(attempts==0){[self cleanup]; [self alert:@"Не удалось сохранить" text:@"Попробуйте ещё раз."];return;} dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self presentExportWhenReady:url attempts:attempts-1];});return;}
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForExportingURLs:@[url] asCopy:YES]; p.delegate=self; self.outputPicker=p; [self presentViewController:p animated:YES completion:nil];
}
- (void)dealloc { if(_temporaryDirectory) [NSFileManager.defaultManager removeItemAtURL:_temporaryDirectory error:nil]; }
@end

// No host-specific hooks. A two-finger long press opens the prototype panel.
@interface AresEntryPoint : NSObject <UIGestureRecognizerDelegate>
@end
@implementation AresEntryPoint
- (void)attach {
    if(![NSThread isMainThread]) {dispatch_async(dispatch_get_main_queue(),^{[self attach];}); return;}
    if(![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.hvosty.app"]) return;
    for(UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if(![scene isKindOfClass:UIWindowScene.class] || scene.activationState!=UISceneActivationStateForegroundActive) continue;
        for(UIWindow *w in ((UIWindowScene *)scene).windows) {
            if(!w.isKeyWindow || !w.rootViewController) continue;
            static char installed; if(objc_getAssociatedObject(w,&installed)) continue;
            UILongPressGestureRecognizer *g=[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(open:)]; g.numberOfTouchesRequired=2; g.minimumPressDuration=1.2; g.cancelsTouchesInView=NO; g.delegate=self; [w addGestureRecognizer:g]; objc_setAssociatedObject(w,&installed,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {return YES;}
- (void)open:(UILongPressGestureRecognizer *)g {
    if(g.state!=UIGestureRecognizerStateBegan) return;
    UIWindow *w=(UIWindow *)g.view; UIViewController *p=w.rootViewController;
    if(!p || p.presentedViewController || !w.isKeyWindow) return;
    AresPanel *panel=[[AresPanel alloc] initWithStyle:UITableViewStyleInsetGrouped];
    UINavigationController *nav=[[UINavigationController alloc] initWithRootViewController:panel]; nav.modalPresentationStyle=UIModalPresentationPageSheet; nav.modalInPresentation=YES; [p presentViewController:nav animated:YES completion:nil];
}
@end
__attribute__((constructor)) static void AresStart(void) {
    dispatch_async(dispatch_get_main_queue(),^{
        static AresEntryPoint *entry; entry=[AresEntryPoint new];
        [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[entry attach];}];
        [NSNotificationCenter.defaultCenter addObserverForName:UIWindowDidBecomeKeyNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){[entry attach];}];
        [entry attach];
    });
}
