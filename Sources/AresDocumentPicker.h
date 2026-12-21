#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, AresDocumentPickerResult) {
    AresDocumentPicked,
    AresDocumentCancelled,
    AresDocumentDismissed,
    AresDocumentUnavailable,
};

// Reports the final system document callback once, closes its completed picker,
// and falls back to a dismissal result when the sheet has no final callback.
void AresPresentDocumentPicker(UIViewController *presenter, UIDocumentPickerViewController *picker,
                               void (^completion)(AresDocumentPickerResult result, NSArray<NSURL *> *urls));
NS_ASSUME_NONNULL_END
