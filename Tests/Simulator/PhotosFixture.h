#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, AresFixtureVideoResult) {
    AresFixtureVideoSaved,
    AresFixtureVideoCancelled,
    AresFixtureVideoPermissionDenied,
    AresFixtureVideoFailed,
};

// Exports the built-in H.264 sample only. Call on main after the add-only
// authorization decision. All callbacks also run on main. Cancellation is
// honored up to submission of the system Photos transaction.
void AresExportFixtureVideo(NSProgress *progress,
    void (^didCopy)(uint64_t copied, uint64_t total),
    void (^willSave)(void),
    void (^completion)(AresFixtureVideoResult result));
NSDictionary *RunFixturePhotos(BOOL granted);

NS_ASSUME_NONNULL_END
