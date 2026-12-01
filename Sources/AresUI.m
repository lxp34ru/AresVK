#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>
#import "AresCore.h"
#import "AresRuntime.h"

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
@interface AresPanel : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic,strong) NSArray<NSString *> *groups;
@property(nonatomic,strong) NSArray<NSArray<NSNumber *> *> *rows;
@property(nonatomic,strong) NSURL *temporaryDirectory;
@property(nonatomic,weak) UIDocumentPickerViewController *inputPicker;
@property(nonatomic,weak) UIDocumentPickerViewController *outputPicker;
@property(nonatomic) BOOL exporting;
@end
@implementation AresPanel
- (void)viewDidLoad {
    [super viewDidLoad]; self.title=@"AresVK";
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closePanel)];
    NSMutableArray *groups=[NSMutableArray array]; NSMutableDictionary *map=[NSMutableDictionary dictionary];
    for (NSUInteger i=0;i<catalogCount;i++) { NSString *g=catalog[i].group; if (!map[g]) { map[g]=[NSMutableArray array]; [groups addObject:g]; } [map[g] addObject:@(i)]; }
    self.groups=groups; NSMutableArray *rows=[NSMutableArray array]; for(NSString *g in groups) [rows addObject:map[g]]; self.rows=rows;
    self.tableView.rowHeight=UITableViewAutomaticDimension; self.tableView.estimatedRowHeight=66;
    UILabel *header=[[UILabel alloc] initWithFrame:CGRectMake(0,0,320,78)]; header.text=@"AresVK 0.1 · разработка\nФункции включаются только после проверки."; header.numberOfLines=0; header.textAlignment=NSTextAlignmentCenter; header.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]; header.textColor=UIColor.secondaryLabelColor; self.tableView.tableHeaderView=header;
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
        [self alert:@"Диагностика" text:[NSString stringWithFormat:@"AresVK 0.1\nВК: %@ (%@)\nЦелевая сборка: %@\nАдаптеры VK пока не установлены.",NSBundle.mainBundle.infoDictionary[@"CFBundleShortVersionString"]?:@"?",NSBundle.mainBundle.infoDictionary[@"CFBundleVersion"]?:@"?",AresVerifiedHost()?@"совпадает":@"не проверена"]];
    } else if([catalog[i].key isEqualToString:@"LocalAudioExport"]) [self chooseLocalAudio];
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
    self.temporaryDirectory=nil; self.exporting=NO; self.inputPicker=nil; self.outputPicker=nil;
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {[self cleanup];}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if(controller==self.outputPicker){[self cleanup]; return;}
    if(controller!=self.inputPicker || urls.count!=1){[self cleanup];return;}
    NSURL *input=urls.firstObject; self.inputPicker=nil;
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
