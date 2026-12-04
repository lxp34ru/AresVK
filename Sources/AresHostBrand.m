#import "AresHostBrand.h"
#import "AresRuntime.h"
#import "AresDocumentPicker.h"
#import "AresLocalImage.h"
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/runtime.h>

static NSString *const FeedHeader=@"_TtC10VWMarble2518MainFeedHeaderView";
static NSString *const EnabledKey=@"AresVK.FeedBrand.enabled";
static NSString *const TextKey=@"AresVK.FeedBrand.text";
static NSString *const IconKey=@"AresVK.FeedBrand.icon";
static NSString *customText;
static UIImage *customIcon;
static BOOL brandEnabled;
static __weak UIViewController *lastMain;
static __weak UILabel *leasedLabel;
static NSAttributedString *originalStyle,*installedTitle;
static NSString *originalText;

static NSString *BrandText(id value){
    if(![value isKindOfClass:NSString.class] || [value length]>24 ||
       [value rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location!=NSNotFound)return nil;
    return [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
}

static void ClearLease(void){
    UILabel *label=leasedLabel;
    if(installedTitle && [label.attributedText isEqualToAttributedString:installedTitle]){
        if(originalStyle)label.attributedText=originalStyle;
        else label.text=originalText;
    }
    leasedLabel=nil;originalStyle=nil;installedTitle=nil;originalText=nil;
}

static void RefreshBrand(void){
    ClearLease();
    [lastMain.viewIfLoaded setNeedsLayout];
}

AresStatus AresHostBrandStatus(void){
    AresStatus status=AresMainLayoutStatus();
    if(status!=ARES_READY)return status;
    Class header=NSClassFromString(FeedHeader);
    return [header isSubclassOfClass:UIView.class]?ARES_READY:ARES_CLASS_MISSING;
}

static NSArray<UIView *> *BrandSubviews(UIView *root,NSUInteger limit){
    if(!root.window || root.hidden || root.alpha<=0.01)return @[];
    NSMutableArray<UIView *> *pending=[NSMutableArray arrayWithObject:root];
    for(NSUInteger i=0;i<pending.count;i++){
        UIView *view=pending[i];
        if([view isKindOfClass:UIControl.class] || [view isKindOfClass:UICollectionView.class])continue;
        NSArray<UIView *> *children=view.subviews;
        if([view isKindOfClass:UITableView.class]){
            UIView *header=((UITableView *)view).tableHeaderView;
            children=header?@[header]:@[];
        }
        for(UIView *child in children){
            if(child.hidden || child.alpha<=0.01 || child.window!=root.window)continue;
            if(pending.count>=limit)return @[];
            [pending addObject:child];
        }
    }
    return pending;
}

static UILabel *NativeBrandLabel(UIView *root){
    Class headerClass=NSClassFromString(FeedHeader);
    UIView *header=nil;
    for(UIView *view in BrandSubviews(root,160)){
        if(object_getClass(view)!=headerClass)continue;
        if(header)return nil;
        header=view;
    }
    if(!header)return nil;
    UILabel *match=nil;
    for(UIView *view in BrandSubviews(header,36)){
        if(![view isKindOfClass:UILabel.class])continue;
        UILabel *label=(UILabel *)view;
        NSString *text=label.text;
        if(!text.length || ([text caseInsensitiveCompare:@"вконтакте"]!=NSOrderedSame &&
                            [text caseInsensitiveCompare:@"вкусняшка"]!=NSOrderedSame))continue;
        if(match)return nil;
        match=label;
    }
    return match;
}

static BOOL RemainsInBrandHeader(UILabel *label,UIView *root){
    Class header=NSClassFromString(FeedHeader);
    BOOL found=NO;
    for(UIView *view=label;view;view=view.superview){
        if(view.hidden || view.alpha<=0.01)return NO;
        if(object_getClass(view)==header)found=YES;
        if(view==root)return found;
    }
    return NO;
}

void AresApplyHostBrand(UIViewController *main){
    if(!brandEnabled || (!customText.length && !customIcon) || !AresVerifiedHost())return;
    UIWindow *window=main.viewIfLoaded.window;
    if(!window.isKeyWindow || window.windowScene.activationState!=UISceneActivationStateForegroundActive)return;
    lastMain=main;
    UILabel *current=leasedLabel;
    if(current.window==window && RemainsInBrandHeader(current,main.viewIfLoaded) &&
       [current.attributedText isEqualToAttributedString:installedTitle] &&
       installedTitle.size.width<=CGRectGetWidth(current.bounds) && installedTitle.size.height<=CGRectGetHeight(current.bounds))return;
    ClearLease();
    UILabel *label=NativeBrandLabel(main.viewIfLoaded);
    if(!label || CGRectIsEmpty(label.bounds) || !label.font || !label.textColor)return;
    NSDictionary *attrs=label.attributedText.length?
        [label.attributedText attributesAtIndex:0 effectiveRange:NULL]:
        @{NSFontAttributeName:label.font,NSForegroundColorAttributeName:label.textColor};
    NSMutableAttributedString *title=[[NSMutableAttributedString alloc] initWithString:customText.length?customText:label.text attributes:attrs];
    if(customIcon){
        CGFloat size=MIN(16,label.font.capHeight);
        NSTextAttachment *attachment=[NSTextAttachment new];
        attachment.image=customIcon;
        attachment.bounds=CGRectMake(0,0,size,size);
        [title insertAttributedString:[[NSAttributedString alloc] initWithString:@" " attributes:attrs] atIndex:0];
        [title insertAttributedString:[NSAttributedString attributedStringWithAttachment:attachment] atIndex:0];
    }
    if(title.size.width>CGRectGetWidth(label.bounds) || title.size.height>CGRectGetHeight(label.bounds))return;
    leasedLabel=label;originalText=[label.text copy];originalStyle=[label.attributedText copy];
    installedTitle=[title copy];
    label.attributedText=installedTitle;
}

static UIImage *StoredIcon(NSData *data){
    if(!data.length || data.length>24576)return nil;
    CGImageSourceRef source=CGImageSourceCreateWithData((__bridge CFDataRef)data,NULL);
    if(!source)return nil;
    NSDictionary *properties=CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source,0,NULL));
    NSUInteger width=[properties[(__bridge NSString *)kCGImagePropertyPixelWidth] unsignedIntegerValue];
    NSUInteger height=[properties[(__bridge NSString *)kCGImagePropertyPixelHeight] unsignedIntegerValue];
    BOOL expected=CGImageSourceGetCount(source)==1 && width && height && width<=48 && height<=48;
    CFRelease(source);
    return expected?[UIImage imageWithData:data]:nil;
}

void AresRestoreHostBrand(void){
    if(!AresVerifiedHost())return;
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    customText=BrandText([defaults objectForKey:TextKey]);
    customIcon=StoredIcon([defaults dataForKey:IconKey]);
    brandEnabled=[defaults boolForKey:EnabledKey] && AresHostBrandStatus()==ARES_READY && AresInstallMainLayout()==ARES_READY;
}

void AresResetHostBrand(void){
    if(!NSThread.isMainThread || !AresVerifiedHost())return;
    brandEnabled=NO;customText=nil;customIcon=nil;
    for(NSString *key in @[EnabledKey,TextKey,IconKey])[NSUserDefaults.standardUserDefaults removeObjectForKey:key];
    RefreshBrand();
}

@interface AresBrandEditor : UITableViewController <UITextFieldDelegate>
@property(nonatomic) BOOL pickingIcon;
@end
@implementation AresBrandEditor
- (void)viewDidLoad{
    [super viewDidLoad];
    self.title=@"Модифицировать «Островок»";
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section{return customIcon?4:3;}
- (NSString *)tableView:(UITableView *)table titleForFooterInSection:(NSInteger)section{
    return @"Оформление применяется к штатной надписи в заголовке ленты.";
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path{
    UITableViewCell *cell=[[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.textLabel.font=[UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    cell.textLabel.adjustsFontForContentSizeCategory=YES;
    cell.textLabel.numberOfLines=0;
    if(path.row==0){
        cell.textLabel.text=@"Модифицировать «Островок»";
        cell.selectionStyle=UITableViewCellSelectionStyleNone;
        UISwitch *toggle=[UISwitch new];
        toggle.on=brandEnabled;
        toggle.accessibilityLabel=cell.textLabel.text;
        [toggle addTarget:self action:@selector(changeBrand:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView=toggle;
    }else if(path.row==3){
        cell.textLabel.text=@"Вернуть штатную иконку";
        cell.textLabel.textColor=self.view.tintColor;
    }else{
        cell.textLabel.text=path.row==1?@"Текст островка":@"Иконка островка";
        cell.detailTextLabel.text=path.row==1?(customText.length?customText:@"По умолчанию"):(customIcon?@"Выбрана":@"По умолчанию");
        cell.accessoryType=UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}
- (void)changeBrand:(UISwitch *)toggle{
    if(toggle.on && (AresHostBrandStatus()!=ARES_READY || AresInstallMainLayout()!=ARES_READY)){
        toggle.on=brandEnabled;return;
    }
    brandEnabled=toggle.on;
    [NSUserDefaults.standardUserDefaults setBool:brandEnabled forKey:EnabledKey];
    RefreshBrand();
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path{
    [table deselectRowAtIndexPath:path animated:YES];
    if(path.row==0 || self.presentedViewController || self.pickingIcon)return;
    if(path.row==3){
        customIcon=nil;
        [NSUserDefaults.standardUserDefaults removeObjectForKey:IconKey];
        RefreshBrand();[table reloadData];
        return;
    }
    if(path.row==1){
        UIAlertController *editor=[UIAlertController alertControllerWithTitle:@"Текст островка" message:@"Пустое поле возвращает штатную надпись. До 24 символов." preferredStyle:UIAlertControllerStyleAlert];
        [editor addTextFieldWithConfigurationHandler:^(UITextField *field){field.text=customText;field.delegate=self;}];
        [editor addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        __weak UIAlertController *weak=editor;
        [editor addAction:[UIAlertAction actionWithTitle:@"Сохранить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action){
            NSString *text=BrandText(weak.textFields.firstObject.text);
            if(!text)return;
            customText=text;
            [NSUserDefaults.standardUserDefaults setObject:text forKey:TextKey];
            RefreshBrand();[table reloadData];
        }]];
        [self presentViewController:editor animated:YES completion:nil];
        return;
    }
    self.pickingIcon=YES;
    UIDocumentPickerViewController *picker=[[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeImage] asCopy:YES];
    picker.allowsMultipleSelection=NO;
    __weak AresBrandEditor *weak=self;
    AresPresentDocumentPicker(self,picker,^(AresDocumentPickerResult result,NSArray<NSURL *> *urls){
        AresBrandEditor *panel=weak;
        if(result!=AresDocumentPicked || urls.count!=1){
            panel.pickingIcon=NO;return;
        }
        NSURL *url=urls.firstObject;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0),^{
            NSData *icon=AresReadLocalPNG(url,48,24576);
            dispatch_async(dispatch_get_main_queue(),^{
                AresBrandEditor *current=weak;
                if(!current)return;
                current.pickingIcon=NO;
                if(!current.viewIfLoaded.window || current.navigationController.topViewController!=current)return;
                UIImage *image=StoredIcon(icon);
                if(!image){
                    UIAlertController *error=[UIAlertController alertControllerWithTitle:@"Иконка островка" message:@"Не удалось открыть выбранное изображение." preferredStyle:UIAlertControllerStyleAlert];
                    [error addAction:[UIAlertAction actionWithTitle:@"Понятно" style:UIAlertActionStyleCancel handler:nil]];
                    if(!current.presentedViewController)[current presentViewController:error animated:YES completion:nil];
                    return;
                }
                customIcon=image;
                [NSUserDefaults.standardUserDefaults setObject:icon forKey:IconKey];
                RefreshBrand();[current.tableView reloadData];
            });
        });
    });
}
- (BOOL)textField:(UITextField *)field shouldChangeCharactersInRange:(NSRange)range replacementString:(NSString *)replacement{
    NSString *current=field.text?:@"";
    if(range.location>current.length || range.length>current.length-range.location)return NO;
    return BrandText([current stringByReplacingCharactersInRange:range withString:replacement])!=nil;
}
@end

void AresPresentHostBrand(UIViewController *presenter){
    if(AresHostBrandStatus()!=ARES_READY || !presenter.viewIfLoaded.window || presenter.presentedViewController)return;
    AresBrandEditor *editor=[[AresBrandEditor alloc] initWithStyle:UITableViewStyleInsetGrouped];
    [presenter.navigationController pushViewController:editor animated:YES];
}
