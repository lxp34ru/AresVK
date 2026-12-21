# Contextual actions and subordinate options

These entries remain in the full inventory. They are not independent settings switches. Their future implementations belong in the corresponding host screens, not as duplicate entries in the main menu. This does not mark them implemented.

| Entry | Related feature |
|---|---|
| CopyLink | AddCbAction |
| CopyRepostsText | FeedCopy |
| DownloadAllImages | FeedDownload |
| DownloadAllStories | DownloadStories |
| DownloadAudio | MusicDownload |
| DownloadChapter | VideoDownload |
| DownloadClip | ClipsDownload |
| DownloadImage | FeedDownload |
| DownloadStory | DownloadStories |
| DownloadVideo | VideoDownload |
| InactiveTabs | ActiveTabs |
| MarkAsPlayed | NoDmReceipt |
| MarkAsSeen | NoDmReceipt |
| MarkAsViewed | NoStoriesReceipt |
| NotchImage | ModifyNotch |
| NotchText | ModifyNotch |
| OpenArticle | FeedCopy |
| OpenFromLink | AddCbAction |
| SendSilently | SendActivity |
| TranslateText | FeedTranslate |

Partial source adapters now exist for CopyRepostsText and OpenArticle under FeedCopy. Neither is an independent switch. CopyRepostsText uses the verified TextKitLabel text getter only in the exact repost container; OpenArticle calls the existing legacy card's native tap handler. Other routes remain planned or partial according to the inventory. No device claim.

TranslateText now has a partial FeedTranslate context action for visible plain post text via Apple's system translation UI. It is not a separate settings switch. Chat route and LanguageHeader preference remain planned.

DownloadImage now has a narrow FeedDownload action saving the current verified loaded editable photo; DownloadAllImages remains planned. CopyLink now provides the reference link-field label in a manual input fallback for the existing clipboard route. Neither is a duplicate switch.

The DownloadImage action now prefers the exact already-authorized originalVariant.src when available. It downloads only a verified direct HTTPS still image (JPEG/PNG/HEIC, 32 MiB/40 MP), validates actual format with ImageIO, and saves through Photos. If no original URL is exposed, the existing loaded-image fallback explicitly reports that limitation. Batch photos remain planned.

DownloadAllImages now has a partial same-cell original-photo batch path under FeedDownload. The action appears only when all recognized exact visible photo views in that cell have unique eligible original URLs (2–10). Confirmation discloses cell scope; all files must validate before one Photos transaction. Other cells/album routes remain unverified.

DownloadStories/DownloadStory have a partial original still-photo route via the exact native story context controller's visible interactive preview, only with native see/edit permission and no known restrictions. The native menu-row placement, video and DownloadAllStories remain planned/unverified.

DownloadAllStories now has a narrow own-story batch adapter in an existing native panel UIMenu. Requires exact selected item/visible cell/container and all 2–10 original editable photo stories eligible; no video or unknown model conversion. No separate setting.

Photo transfer hardening: the shared rolling storage budget now reserves space for the current original and a later library copy of all earlier staged originals. Unknown sizes use observed bytes; the actual current/aggregate limits remain 32/96 MiB. The initial storage check only requires the 32 MiB reserve instead of assuming every batch reaches its maximum size. Before the single Photos transaction, all staged bytes plus reserve are rechecked. This is a conservative capacity estimate, not a guarantee of Photos' internal storage requirements. No extra menus or change to eligible native media.

Original photo transfers now allow a single fresh retry per photo after a transient NSURL transport error, while active and only before a staged file was accepted. The next attempt revalidates the current source, exact native context eligibility and Photos add-only authorization. An old callback cannot restart the next file; the retry counter resets only after successful validation of the current original. Cancellation, redirects, authorization/certificate failures, policy/storage failures and a second failure do not retry. The entire batch still commits to Photos only once after all originals validate. This source behavior has not yet been executed against the real host.

Video/clip preparation: the shared AresVideoFilePolicy provides a conservative direct MP4/MOV source/response and container structure gate for a future verified native export action. It is not connected to a context menu or a downloader yet. A native offline-cache flag cannot satisfy the explicit device-export gate. Chapter, voice and clip audio routes remain planned. No new standalone switches.

Direct video validation also has an asynchronous local AVFoundation metadata probe, requiring a playable video track, finite positive duration and no reported protected content. This remains a prerequisite only: it is not a native download action, does not verify every frame or prove all rights/restrictions, and its generated-file tests require current CI.

Video staging now has a shared asynchronous AresVideoExportFile helper for a completed local file. Bounded descriptor-based copy (64 KiB buffer), unique private directory, original size/timestamp checks, free-space budget, post-copy AVFoundation validation and idempotent cleanup. It is not a native downloader or Photos/Files UI adapter; explicit export permission must still be verified by the eventual caller.

Authorized completed video export has a guarded add-only Photos entry point, cancellable 64 KiB staging, progress updates throttled to four per second, eligibility revalidation before committing, and a single creation transaction. The 10-second AVFoundation loading deadline prevents indefinite metadata callback waiting; cancel while probing is observed on completion. No VK context action is wired yet, and no existing media permission or visibility flag is modified.

The video Photos session now includes a direct authorized HTTPS MP4/MOV download route, with an ephemeral session, no redirects/credentials/cookies, exact source and length checks, bounded transient retry, rolling size/storage checks and cancellation before the Photos transaction. The native caller is not yet available; explicit current device-export eligibility and exact URL identity must be provided by that caller. No access flags or authorization changed.

DownloadVoice / ClipsAudioDownload preparation uses the shared explicit-kind authorized audio downloader and Files staging, with the exact source and native eligibility callback required. The voice and clip audio native adapters remain planned because current verified metadata lacks their model/permission contract. Ogg/Opus acceptance is not promised merely because the URL extension is allowed: the existing Apple decoder must open the completed file. No video-to-audio extraction or protected stream extraction is added.

Photo responses reject compressed/partial responses and require exact declared final byte count when known. Cancellation during background file validation keeps ownership until validation finishes; no cancellation of a Photos transaction already committed. The transaction submits original file resources, and full success is reported only if all creation requests were submitted and Photos reports success. Real gallery and private host adapter behavior remain unverified.

The existing ChatController message translation action now has a partial FeedTranslate/TranslateText adapter to the common Apple bridge, without a duplicate menu item. Unavailable, disabled or unsafe presentation contexts call the unchanged native handler. See [source contract and physical matrix](chat_translation.md). LanguageHeader is already implemented as a partial system-language preference; old preparation notes above are historical.
