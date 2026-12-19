#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
// Only the three fields of the outgoing screenshot service action are read.
NSDictionary * _Nullable AresScreenshotIdentity(id _Nullable method,id _Nullable parameters);
id _Nullable AresWithScreenshotScope(id client,NSDictionary * _Nullable identity,id _Nullable (^body)(void));
BOOL AresScreenshotScopeActive(id client);
BOOL AresScreenshotScopeMatches(id client,id method,id parameters);
BOOL AresScreenshotRequestHandled(id client,id request);
// YES means the scoped request was handled, including repeat submission of the
// same object. NO leaves ownership/completion entirely with the caller.
BOOL AresCancelScopedScreenshot(id client,id request,id method,id parameters,id result,
                               void (^cancel)(void),void (^deliver)(dispatch_block_t),void (^handler)(id));
NS_ASSUME_NONNULL_END
