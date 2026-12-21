# Native message translation

The verified Hvosty 1.0.4 (29) main image owns `ChatController actionHistoryTranslateMessageWithCmid:peer:text:` with encoding `v40@0:8q16q24@32`. Main executable SHA256: `ac7be5ccca37347695620d69c035333455bb28b3566a76968162ceaed7027e36`; UUID: `1fb96056-4600-3aad-97c1-4d93bdb85ebe`.

The partial FeedTranslate / TranslateText adapter now also uses this existing user-chosen action. It receives the text and message/conversation identity from the native callback, without fetching message history. It opens the same Apple Translation controller used for posts, including the existing LanguageHeader choice on supported iOS versions. No extra switch or duplicate chat-menu item is created; the original Orwell titles remain.

Activation requires the exact host identity, own method/ABI, a captured implementation from that class image, the existing feed route and the public translation bridge. It is off by default and session-only. Reset disables the shared FeedTranslate flag. Neither JSON import nor launch starts translation.

The native original is called once with unchanged arguments when disabled, off-main, unknown/subclassed, unsupported, or outside the active visible chat. The presenter must share the chat's key foreground window and be the chat or its visible descendant, with no modal/transition. Text must be a nonempty bounded NSString of at most 12,000 UTF-16 units, without NUL; cmid must be positive and peer nonzero. No delayed action is queued against a potentially changed chat. If the bridge cannot construct a controller, the native action runs normally.

The Foundation policy fixture covers missing/invalid identities, visibility, invalid/empty/NUL text, the exact length boundary and immutable snapshots. The independent Simulator checks that both probe and install reject its wrong host. ARM64 compile/link and Clang analysis cover the actual adapter. Native menu visibility, presentation timing, all message layouts, actual translation/language availability and physical Hvosty behavior still require device acceptance; source/fixture success cannot establish them.

Source `67dc1aea0192ee4fe881812c858c2622faa2c5bd` passed [native policies / ARM64 build 50798599768](https://github.com/lxp34ru/AresVK/actions/runs/50798599768): the complete own-method/text policy fixture, full production compile/link and targeted Clang analysis, with Xcode 16.4 / SDK 18.5. This is compilation and own-model evidence; the real chat callback was not executed.

Device matrix: native action with FeedTranslate off/on; ordinary text and multiline text; incoming/outgoing messages; group/community peers; pending/empty/overlong message fallback; native context menu dismissal; another open modal; background and return; Reset; cold launch; automatic/selected language; missing language resource and user cancellation. Confirm the original handler on each fallback and no duplicate presentation. No device result has been recorded.
