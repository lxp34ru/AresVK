#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN
typedef NS_ENUM(NSInteger, AresDocumentPickerResult) {
    AresDocumentPicked,
    AresDocumentCancelled,
    AresDocumentDismissed,
    AresDocumentUnavailable,
};

// Reports the final system document callback once, with a fallback for sheet dismissal.
void AresPresentDocumentPicker(UIViewController *presenter, UIDocumentPickerViewController *picker,
                               void (^completion)(AresDocumentPickerResult result, NSArray<NSURL *> *urls));
NS_ASSUME_NONNULL_END
