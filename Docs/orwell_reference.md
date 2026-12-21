# OrwellVK 1.2 interaction reference
Behavior and placement research is based on the Russian localization in the supplied OrwellVK_1.2_LocalCleanup_TEST1.deb. The AresVK catalog was also checked against the public Russian strings from OrwellVK 1.2 by dvntm. The four settings with adjusted titles are FeedDownload, MusicDownload, ProfileInfo and ProfilePic. DownloadAllImages uses the original count-based title in the context menu. LocalDiagnostics has an AresVK-specific title. [OrwellVK 1.2 Russian strings](https://raw.githubusercontent.com/dayanch96/OrwellVK/v1.2/Localizations/ru.lproj/Localizable.strings)

| Feature | Original interaction to preserve |
|---|---|
| MusicDownload | Save a track into Files |
| DownloadViaChips | Existing player download control also saves to Files |
| FeedDownload | Long press on post, repost or bookmark; select available media; also in chat |
| DownloadStories | Story context menu download action |
| ClipsDownload | Download action in clip action panel |
| ClipsAudioDownload | Save available clip audio |
| DownloadVoice | Save voice messages |
| VideoDownload | Whole video or individual episodes |
| NativeProgress | Video download progress inside the player, not a global overlay |
| NoCreateStory | Hide create-story button |
| FeedNoStoryBanner | Hide stories banner |
| HidePeerBanner | Hide banner on Messages tab |
| NoCallButton / NoVideoCallButton | Hide matching call button on chat navigation |
| DisableSwipeToCam | Disable leftward camera-opening swipe on main tab only |
| HideWidgets | Hide widgets below system icons in Services tab |
| AddCbAction | Context-menu action on tabs opens VK clipboard link in VK |
| AutoCheckCb | On app start, check VK clipboard link and offer to open; privacy-safe implementation needs explicit opt-in |
| SafariRedirect | External (non-VK) links open in Safari |
| FeedNoFriends / FeedNoCreators / FeedNoClips / FeedNoMiniApps / FeedNoVKVids | Hide corresponding recommendation blocks, not all content of that kind |
| RemoveDocs / RemoveFaves / RemoveQrScan / RemoveSecurity / RemoveSupport / RemoveVKPay | Hide corresponding native menu entries |
| ProfilePic | Long press on profile photo/banner to show full-size photo; only content the account is permitted to access |

User override: no separate downloaded-music collection or import/player. AudioDeleteConfirmation is a localized message, not a standalone settings feature. Preserve existing exclusions and do not bypass access restrictions.

## Direct native video export

VideoDownload, ClipsDownload and their three contextual actions have a guarded current-player adapter. A long press on the exact native load button offers the original DownloadVideo, DownloadClip or DownloadChapter title according to the loaded model. The latter saves the already-playing episode. The existing clip overlay and an episode-selection panel remain unfinished. The native model must explicitly allow saving to the device and provide a direct MP4. The common bounded transfer, AVFoundation probe and add-only Photos writer handle the operation. Native menus take precedence and device acceptance is pending.

## Remaining activity and receipt controls

Original NoVoice and NoRecording suppress recording notifications. NoPicture, NoVideo and NoDocument suppress uploading notifications. SendActivity creates an outgoing activity explicitly. Their exact native activity values remain unconfirmed. The reflected Swift case order alone cannot define an Objective-C raw value. NoDmEye hides the mod's manual-read button, while NoStoriesEye hides its manual-view action in the story context menu. Those controls depend on the corresponding receipt and manual-action implementation. UserPlatform replaces a generic indicator with the other participant's device platform. The visible VKOnlineInfo mobile flag does not distinguish an operating system. [Original localization](https://raw.githubusercontent.com/dayanch96/OrwellVK/v1.2/Localizations/ru.lproj/Localizable.strings) · [Swift enum ABI](https://github.com/swiftlang/swift/blob/main/docs/ABIStabilityManifesto.md)

## Four requested entries — actual upstream description
Russian localization rechecked: NoMusicRestricts removes music limits except regional ones; NoSsDetection suppresses the chat partner's screenshot notification; UnBlacklist allows seeing profiles of people who blocked the user; UnNSFW removes age restrictions. These remain explicit inventory positions. A source adapter or fixture result does not establish the full upstream behavior.

## NoSsDetection implementation note
The old protectWithoutNotificationsWithView: prototype has been replaced with a scoped outgoing messages.sendService/chat_screenshot cancellation adapter and the exact Orwell switch label. The source uses the native request/result/queue contracts and leaves screenshot observers and capture protections intact. Its [evidence, tests and physical acceptance matrix](screenshot_privacy.md) are tracked separately. Suppression as seen by the other participant is still unverified. NoMusicRestricts, UnBlacklist and UnNSFW remain planned.

## AutoCheckCb interaction
The opt-in launch check is implemented with UIPasteboard pattern detection, then an explicit confirmation before reading a VK link. No automatic navigation or silent clipboard content reads. The on/off preference persists outside the schema-1 settings export; reset disables it. This is a deliberate privacy-preserving difference from older clipboard implementations; native host behavior is still device-unverified.

Backlog classification records user-requested scope, not feasibility, authorization or working implementation. All four entries must be evaluated against the reference behavior; unverified prototypes must not be described as finished.

## ClearCache / AutoClearCache
The manual and launch-time controls follow the original labels and location. The current partial adapter clears only the standard shared NSURLCache; it does not claim OrwellVK's complete cache scope. Host-specific cache APIs have not been verified. No recursive deletion of the host sandbox or saved media. AutoClearCache defaults off and persists separately from schema-1 export; reset disables it.

## Search and side-menu visibility batch
The supplied OrwellVK RU/EN localization identifies ten search-result categories and six menu rows. The new adapters preserve the setting labels and target screens, but deliberately avoid filtering undocumented model arrays or changing their index contracts. Search hides uniquely matched non-selected native controls only after checking a complete, ordered one-row mapping. Side menu hides matching rows and suppresses their selection without deleting native menu items. Four factory methods (documents, bookmarks, qrScanner, support) independently corroborate the corresponding row types; no factory methods are modified. VK ID and VK Pay are visual-only as well; security and payment mechanisms are unchanged. Blank space or unsupported UI layouts remain possible. Device verification is required.

## Feed recommendation model batch
Original Russian strings explicitly distinguish recommended users, clips, videos and services from all content of those kinds. New partial adapter recognizes exact model classes and successful outputs of dedicated native parsers; it never uses arbitrary post titles. It does not claim complete ad removal. The dedicated mini-app parser also accepts isGames at initialization, so games-vs-services coverage remains unverified. FeedNoCreators is still planned because the exact recommendation-only model was not identified.

## Profile actions
Original ProfilePic description specifies long press on avatar or banner; ProfileInfo specifies an (i) button in profile description; ShowPlatform shows platform. Partial adaptation uses avatar context actions in the exact profile header (existing native menu preserved); only a visible, already-provided VKPhoto original variant is opened. ProfileInfo currently shows loaded name/ID, not an inline (i) button. ShowPlatform displays only the native visible mobile/VK Messenger indicators, not a guessed OS. Banner and UserPlatform chat icon remain planned. Mini-app parser additionally verified with initWithIsGames:session:; only explicitly observed non-game parser instances are tagged.

## Post copy, main tab design and Services assistant
Rechecked original FeedCopyDesc (copy post description by long press), RedesignedTabsDesc (force new icon-only tab design), and DisableMarusyaDesc (prevent microphone activation in Services). Partial implementations are respectively a contextual action on one read-only PostTextView, the exact main-controller design flag and the exact Services assistant icon update. A complete microphone activation block, native configuration of hidden tabs and all alternate post/repost layouts are not established. Do not equate an icon with a permission or a getter with a rebuilt tab bar.

## StartupTab / MsgBadge
Original StartupTab is a tab choice; original BadgeTip explicitly says one space hides the badge. AresVK now provides a persisted native choice and a badge text field (empty resets, one space hides). Stable native statName and actual current controller identity are required; unknown layouts are left untouched. No new tabs, navigation or unread-count modifications. ActiveTabs and InactiveTabs are partial; the native customization contract still requires device verification.

## ActiveTabs / InactiveTabs
The original strings specify displayed/hidden tabs, at least one, up to six, and a long-press action «Настроить нижнее меню». AresVK adds that action to the shared existing tab UIMenu route and uses native setItems:animated: for exact current items. The current selected tab cannot be removed. Hidden items can be returned within the same native composition. The existing editor now offers native drag reordering, explicit Save/Cancel and restoration of the original order; hidden items retain their positions. Local layout persistence and a guarded first-foreground restoration attempt are now implemented by stable identity only. Native rebuilds later in the session remain authoritative. Actual restart and deep-link behavior require device verification. No standalone duplicate settings switch is created for InactiveTabs.

## FeedPostAsImage
The original Russian description explicitly says saving a post as a photo to the gallery. The partial action now uses the existing post context interaction and Apple's Photos add-only API. It captures only the fully visible exact native cell; assembling entire multi-cell or long posts is not implemented. FeedCopy and FeedPostAsImage share one native layout hook, with independent toggles.

## HideWidgets
Original description: hides widgets below the system icons in Services. The partial adapter hides only exact TopContentWidgetCell inside the confirmed native Services showcase collection. System icons, unknown cell types, model counts and navigation remain unchanged. Other widget types and collapsing unused space require real host validation.

## DisableTracking
Rechecked original RU RemoveTrackingDesc («Запрещает запросы трекинга по приложению») and EN counterpart. Current partial adapter suppresses only three exact post-text analytics callbacks. This is intentionally narrower than app-wide tracking requests; no global network mutation, account/security or media accounting interception. Do not equate this with complete tracking protection.

## CopyRepostsText / OpenArticle
Original RU labels are «Скопировать текст репоста» and «Открыть статью». Implemented as subordinate actions of FeedCopy in confirmed existing views. No new setting or invented URL route; the article uses native handling, not the separate Orwell online-mode prompt. Current legacy/native layout coverage is partial.

## FeedTranslate / TranslateText
The original description explicitly specifies translating post text/descriptions by long press. Technical adaptation uses Apple's public Translation framework rather than an invented native VK post translation selector or a third-party endpoint. Existing context menu and separate FeedTranslate toggle, system language choice; the persisted LanguageHeader choice and chat route are not implemented. Reference: https://developer.apple.com/documentation/translation and https://developer.apple.com/documentation/translation/translating-text-within-your-app .

LanguageHeader is an existing OrwellVK Russian label («Язык перевода»), not an invented feature. The adaptation uses the languages actually returned by Apple LanguageAvailability rather than an invented fixed list, with an explicit target through TranslationSession.Configuration on iOS 18+. The automatic system sheet remains available. No persistent language preference is included in the visual JSON import.

EcoGraffitiesDesc says compress graffiti for fast sending, useful for sticker imitation. The experimental adaptation uses only the native graffiti preview's image argument, with a conservative 1024px longest-side target, not a global image hook. Native send callback is unchanged; compressed upload size and behavior are not inferred from metadata.

## FeedDownload / DownloadImage / CopyLink
The original strings describe media download and a «Скачать фото» action; the initial adapter saves an already-loaded editable photo only, not the original network file or all media. The reference label «Ссылка» is reused for a manual input fallback of «Перейти по ссылке» when the clipboard is invalid; exact original field placement was not established. No new settings categories or independent switches.

DownloadAllImages uses the number of eligible photos in the current visible cell for the context action and confirmation titles. It is an action within FeedDownload.

DownloadStoriesDesc in supplied OrwellVK: «Добавляет кнопку загрузки в контекстное меню историй». DownloadStory is «Скачать историю», DownloadAllStories is «Скачать все истории». The initial adaptation uses a preview context action inside the exact native context controller, not a proven replacement of the original menu-row placement. Only eligible editable photo stories; no video or batch story claim.

DownloadAllStories now reuses the native panel menu and original «Скачать все истории» label when an exact own-story container qualifies. No new standalone menu or automatic downloads.

FeedNoCreators original RU description «Скрывает блок с рекомендуемыми авторами», label «Скрыть “Авторы для вас”»; EN «Hide \"Creators for You\"». Partial visual-only adapter requires exact author-list and sibling header classes plus the exact title in a native UILabel within the current main feed. No equivalence to recommended channels is assumed.
