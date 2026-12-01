#import "AresAudioLibrary.h"
#import "AresAudioStore.h"
#import <AVFoundation/AVFoundation.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface AresAudioLibrary : UITableViewController <UIDocumentPickerDelegate,AVAudioPlayerDelegate>
@property(nonatomic,strong) AresAudioStore *store;
@property(nonatomic,copy) NSArray<NSURL *> *items;
@property(nonatomic,strong) AVAudioPlayer *player;
@property(nonatomic,strong) NSURL *playing;
@property(nonatomic,weak) UIDocumentPickerViewController *importPicker;
@property(nonatomic) BOOL busy;
@property(nonatomic,strong) UIColor *hostTint;
@end
@implementation AresAudioLibrary
- (void)viewDidLoad{
    [super viewDidLoad];self.title=@"Аудиозаписи";
    if(self.hostTint)self.view.tintColor=self.hostTint;
    self.navigationItem.largeTitleDisplayMode=UINavigationItemLargeTitleDisplayModeNever;
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    if(support)self.store=[[AresAudioStore alloc] initWithDirectory:[support URLByAppendingPathComponent:@"AresVK/ImportedAudio" isDirectory:YES]];
    self.navigationItem.rightBarButtonItem=[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(chooseAudio)];
    self.navigationItem.rightBarButtonItem.accessibilityLabel=@"Импортировать аудиофайл";
    self.tableView.rowHeight=UITableViewAutomaticDimension;self.tableView.estimatedRowHeight=54;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(resign:) name:UIApplicationWillResignActiveNotification object:nil];
    [self reloadItems];
}
- (void)dealloc{[NSNotificationCenter.defaultCenter removeObserver:self];[_player stop];}
- (void)viewWillDisappear:(BOOL)animated{[super viewWillDisappear:animated];[self stopPlayback];}
- (void)resign:(NSNotification *)note{[self stopPlayback];}
- (void)setBusy:(BOOL)busy{
    _busy=busy;
    self.navigationItem.rightBarButtonItem.enabled=!busy && self.store!=nil;
    self.tableView.userInteractionEnabled=!busy;
}
- (void)reloadItems{
    NSError *error=nil;
    NSArray *items=[self.store items:&error];self.items=items?:@[];
    self.navigationItem.rightBarButtonItem.enabled=!!items && !self.busy;
    if(!items){[self showError:error.localizedDescription?:@"Не удалось открыть папку аудиозаписей." attempts:10];}
    [self.tableView reloadData];
}
- (void)showError:(NSString *)message attempts:(NSUInteger)attempts{
    if(!self.viewIfLoaded.window)return;
    if(self.presentedViewController){
        if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self showError:message attempts:attempts-1];});
        return;
    }
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Не удалось выполнить" message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]];[self presentViewController:a animated:YES completion:nil];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)section{return self.items.count;}
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)section{
    return self.items.count?@"Коснитесь аудиозаписи для воспроизведения. Кнопка ⓘ — экспорт или удаление. Только локальные файлы AresVK.":@"Нажмите +, чтобы импортировать доступный аудиофайл из приложения «Файлы». Медиатека не изменяет музыку аккаунта ВК.";
}
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)index{
    UITableViewCell *cell=[t dequeueReusableCellWithIdentifier:@"ares.audio"];
    if(!cell)cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ares.audio"];
    NSURL *url=self.items[index.row];
    BOOL playing=[self.playing isEqual:url] && self.player.isPlaying;
    cell.textLabel.text=url.lastPathComponent;cell.textLabel.numberOfLines=0;cell.textLabel.adjustsFontForContentSizeCategory=YES;
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.detailTextLabel.text=playing?@"Воспроизводится":@"Локальный аудиофайл";cell.detailTextLabel.textColor=UIColor.secondaryLabelColor;
    cell.imageView.image=[UIImage systemImageNamed:playing?@"pause.circle":@"play.circle"];
    cell.accessoryType=UITableViewCellAccessoryDetailButton;return cell;
}
- (void)stopPlayback{
    [self.player stop];self.player.delegate=nil;self.player=nil;self.playing=nil;
    if(self.isViewLoaded)[self.tableView reloadData];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)index{
    [t deselectRowAtIndexPath:index animated:YES];if(self.busy)return;
    NSURL *url=self.items[index.row];
    if([self.playing isEqual:url] && self.player.isPlaying){[self stopPlayback];return;}
    [self stopPlayback];NSError *error=nil;
    AVAudioPlayer *player=[[AVAudioPlayer alloc] initWithContentsOfURL:url error:&error];
    if(!player){[self showError:error.localizedDescription?:@"Не удалось открыть аудиофайл." attempts:0];return;}
    // No audio session category or host player changes.
    player.delegate=self;self.player=player;self.playing=url;
    if(![player play]){[self stopPlayback];[self showError:@"Не удалось начать воспроизведение." attempts:0];return;}
    [t reloadData];
}
- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag{
    if(player==self.player)[self stopPlayback];
}
- (void)audioPlayerDecodeErrorDidOccur:(AVAudioPlayer *)player error:(NSError *)error{
    if(player==self.player){[self stopPlayback];[self showError:error.localizedDescription?:@"Ошибка воспроизведения." attempts:0];}
}
- (void)chooseAudio{
    if(self.busy || self.presentedViewController || !self.store)return;
    [self stopPlayback];self.busy=YES;
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeAudio] asCopy:YES];
    p.allowsMultipleSelection=YES;p.delegate=self;self.importPicker=p;
    [self presentViewController:p animated:YES completion:nil];
}
- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller{
    if(controller==self.importPicker){self.importPicker=nil;self.busy=NO;}
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls{
    if(controller!=self.importPicker)return;
    self.importPicker=nil;NSArray *selected=[urls copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
        NSUInteger failed=0;NSString *firstError=nil;
        for(NSURL *url in selected){
            NSError *error=nil;if(![self.store importAudio:url error:&error]){failed++;if(!firstError)firstError=error.localizedDescription;}
        }
        dispatch_async(dispatch_get_main_queue(),^{
            self.busy=NO;[self reloadItems];
            if(failed)[self showError:[NSString stringWithFormat:@"Не импортировано: %lu из %lu.\n%@",(unsigned long)failed,(unsigned long)selected.count,firstError?:@"Неизвестная ошибка."] attempts:12];
        });
    });
}
- (void)tableView:(UITableView *)t accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)index{
    if(self.busy || self.presentedViewController)return;
    NSURL *url=self.items[index.row];UITableViewCell *cell=[t cellForRowAtIndexPath:index];
    UIAlertController *a=[UIAlertController alertControllerWithTitle:url.lastPathComponent message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Сохранить в «Файлы»" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){[self exportURL:url attempts:12];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Удалить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){[self confirmDelete:url attempts:12];}]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView=cell?:self.view;a.popoverPresentationController.sourceRect=cell?cell.bounds:self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}
- (void)exportURL:(NSURL *)url attempts:(NSUInteger)attempts{
    if(!self.viewIfLoaded.window || self.busy || ![self.items containsObject:url])return;
    if(self.presentedViewController){
        if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self exportURL:url attempts:attempts-1];});
        return;
    }
    [self stopPlayback];
    UIDocumentPickerViewController *p=[[UIDocumentPickerViewController alloc] initForExportingURLs:@[url] asCopy:YES];
    [self presentViewController:p animated:YES completion:nil];
}
- (void)confirmDelete:(NSURL *)url attempts:(NSUInteger)attempts{
    if(!self.viewIfLoaded.window || self.busy || ![self.items containsObject:url])return;
    if(self.presentedViewController){
        if(attempts)dispatch_after(dispatch_time(DISPATCH_TIME_NOW,100*NSEC_PER_MSEC),dispatch_get_main_queue(),^{[self confirmDelete:url attempts:attempts-1];});
        return;
    }
    UIAlertController *a=[UIAlertController alertControllerWithTitle:@"Удалить аудиозапись?" message:url.lastPathComponent preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"Удалить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){
        if([self.playing isEqual:url])[self stopPlayback];
        NSError *error=nil;BOOL ok=[self.store removeAudio:url error:&error];[self reloadItems];
        if(!ok)[self showError:error.localizedDescription?:@"Не удалось удалить файл." attempts:12];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}
@end
UIViewController *AresAudioLibraryController(UIColor *tint){
    AresAudioLibrary *vc=[[AresAudioLibrary alloc] initWithStyle:UITableViewStyleInsetGrouped];vc.hostTint=tint;return vc;
}
