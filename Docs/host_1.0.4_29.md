# Hvosty 1.0.4 (29) — host mapping

## Native own voice context

The main image owns `_TtC8EDFalcon31HistoryCollectionViewController` and its exact collection callbacks `collectionView:contextMenuConfigurationForItemAtIndexPath:point:` (`@48@0:8@16@24{CGPoint=dd}32`), `collectionView:willDisplayContextMenuWithConfiguration:animator:` and `collectionView:willEndContextMenuInteractionWithConfiguration:animator:` (both `v40@0:8@16@24@32`). The original configuration and actions are retained. The UIKit interaction updates its visible menu after the native animator completes. Starting a chosen export waits for native dismissal.

`_TtC8EDFalcon23VoiceMessageContentView` owns `layoutSubviews` (`v16@0:8`) and stores optional `model` and `services`. Verified Swift field metadata names the model `EDFalcon.V92RxLgs9lmfLzg6BBe8We9MbynSst5q.Model` and services `EDFalcon.XI9XTzVFiAvedgdtMvHa2tmP8lDPFsrk`. The model has `duration`, `isOutgoing` and a private Source enum. The remote case carries `audioMessage`, `rootUMID`, `messageUMID` and `attachmentIndex`; the local case is excluded. Source is matched by its active case label, not a guessed integer representation. Services supplies `host`.

The supplied `GWFalconCobalt.framework/GWFalconCobalt` is ARM64, 14,382,320 bytes, UUID `393216bd-3c23-33ec-822d-4d7cc4f662ca`, SHA256 `00240f3a75ec7ad9a8f2e1b81a2421718173fa89c4165dcb5ae9455bed8c013d`. Its `GWFalconCobalt.Domain.AudioMessage` contains `id`, `owner_id`, `duration`, `link_ogg` and other fields. Only those four are selected for the scalar snapshot. Shallow Mirror iteration can transiently box other stored fields; these values are not inspected, serialized, logged or retained beyond the read. The identity type `GWFalconCobalt.U5nykitbUYy6ULNIobOVw8iVaT7tiPvm` contains `peer` and `cmid`. Model callbacks are not invoked. The partial adapter accepts only ordinary own outgoing models with no root identity and matching positive owner/host and duration. Runtime type names, native hierarchy, current-menu timing and real export require physical acceptance. Static field metadata does not establish runtime success.

Local inspection of the supplied main executable; SHA256 ac7be5ccca37347695620d69c035333455bb28b3566a76968162ceaed7027e36. Extracted copy hash verified against original IPA entry. Parsed 27,411 Objective-C class records from main executable (no parse failures in that class-list scan). Only factual class/selector/ABI metadata retained here, no binary or credentials.

## Direct native video sources

Read-only inspection on 2026-12-16 reverified the main SHA256 above and KUCedar SHA256 `3a1b498c27ea0c1d2feca3554c0d63fa891b5ea73cfd6796a4b566dddf2568b5`, UUID `f98257a7-47f3-35d5-84bf-1b90c447cb59`. The framework scan read 809 class records with zero failures.

| Owner | Own selectors and ABI | Use |
| --- | --- | --- |
| VideoPlayerActionsView | layoutSubviews `v16@0:8`, loadButton `@16@0:8`, loadVisibility `B16@0:8` | Exact owner and currently visible native control |
| VKVideoLoadStatusButtonNew | containedVideoObject `@16@0:8` | Current model identity |
| VKVideoPlayerItem | video `@16@0:8` | Optional exact loaded-model wrapper |
| _TtC7KUCedar7VKVideo | download, files, restriction `@16@0:8` | Existing device-export permission, provided sources and restrictions |
| _TtC7KUCedar7VKVideo | canPlay, content_restricted, isRestrictedDonutVideo, isLive, processing, converting, isAds, isClipsAds, isStory, isClip, isInteractive, isInteractiveVideoChapter, hasMP4File `B16@0:8` | Loaded media classification and eligibility |
| VKVideoDownload | canDownloadToDevice `B16@0:8` | Explicit right to save to device |

The adapter accepts only a bounded native NSDictionary with an existing valid HTTPS MP4 under one of the known `mp4_1080` through `mp4_144` keys. Other runtime shapes produce no export action. The MP4 address is never constructed. The native layout, model changes, available gesture and actual file transfer still require a Hvosty device run.

## Feed title, published polls, player progress and image preview

| Class | Selector and encoding | Partial scope |
|---|---|---|
| VKMMainController | viewDidLayoutSubviews `v16@0:8` | Shared layout callback for message badges and the visible brand title in the exact MainFeedHeaderView. The title must match the stock label and fit its existing bounds. |
| OVPollAttachmentView | updateWithPoll: `v24@0:8@16` | Current loaded and closed nonanonymous VKPoll in KUCedar. Each returned percentage must match a visible label paired with the current answer inside OVAttachmentPollAnswersView. |
| VKVideoLoadStatusButtonNew | receiveVideoLoadStatusInfo: `v24@0:8@16`, progressView and containedVideoObject `@16@0:8` | Published percentage on the current video and confirmed player control. VideoPlayerActionsView owns the button through loadButton `@16@0:8` and loadVisibility `B16@0:8`. The exact ring's progress and VKVideoLoadStatusInfo.completePercent both use `d16@0:8`. |
| VKAPLegoGraffitiPreviewController | initWithImage:onSend: `@32@0:8@16@?24`, viewDidLoad `v16@0:8` | User-selected image opens a replacement native preview with the existing image-send block. The native preview retains the Send decision. |

These are source adapters with runtime guards. Confirm layout, visual behavior, cancellation, and receiver reuse on the physical device. [VK poll fields](https://github.com/VKCOM/vk-api-schema/blob/master/polls/objects.json) · [Apple system photo picker](https://developer.apple.com/documentation/photokit/selecting-photos-and-videos-in-ios)

| Class | Selector | ABI | Scope |
|---|---|---|---|
| _TtC14GEFrostMistral32UserSettingsScreenViewController | viewDidAppear: | v20@0:8B16 | Settings entry on the exact controller after the original appearance callback |
| _TtC14GEFrostMistral29Component5TableViewController | tableView:cellForRowAtIndexPath: | @32@0:8@16@24 | Verified immediate superclass and table data-source method, checked at installation |
| ChatController | callInviteViewController:didSelectStartCallForPeerId:userIds:video: | v44@0:8@16q24@32B40 | Partial call confirmation; audio/video distinguished by boolean |
| ChatController | actionHistoryDownloadPhotoWithCMID: | v24@0:8@16 | Native media action candidate, no hook |
| ChatController | actionHistoryDownloadVideoWithCMID: | v24@0:8@16 | Native media action candidate, no hook |
| ChatController | actionHistoryTranslateMessageWithCmid:peer:text: | v40@0:8q16q24@32 | Native translation candidate, no hook |
| ChatController | navigationItemDidUpdate | v16@0:8 | UI candidate, no hook |

The settings entry appears in the footer or header of the screen's single visible, controller-owned UIKit table when a slot is free. The UIKit navigation bar provides a route when the table cannot take the control. With both surfaces unavailable, the two-finger gesture remains available. The runtime adapter checks the exact superclass and data-source ABI. Visibility and navigation still require a physical Hvosty run.

The call callback covers the invitation flow and is off by default. Activation is explicit and session-only.

Main executable LC_UUID: 1fb9605646003aad97c14d93bdb85ebe. The source IPA and inspected executable SHA256 matched. Core 0.4 requires this UUID in addition to bundle ID and version.

## Additional verified Objective-C metadata
The main binary extracted from the source IPA has the same SHA256 as the inspected copy. Parsed 27,411 class records, 0 class parse errors. The navigation base class resolves to UINavigationItem and PromoBannerView/StoriesDiscoverView to UIView via dyld bind entries.

| Class | Selector | ABI |
|---|---|---|
| _TtC8EDFalcon30UserConversationNavigationItem | audioCall / videoCall | v16@0:8 |
| _TtC8EDFalcon33ContactConversationNavigationItem | audioCall / videoCall | v16@0:8 |
| _TtC8EDFalcon30ChatConversationNavigationItem | audioCall | v16@0:8 |
| _TtC8EDFalcon15PromoBannerView | renderChatConversationBarWithData:widthLimit:isChatBannersVKUIEnabled: | v36@0:8@16d24B32 |
| _TtC8EDFalcon15PromoBannerView | renderChatIterativePushBarWithUserName:widthLimit:isChatBannersVKUIEnabled: | v36@0:8@16d24B32 |
| _TtC8EDFalcon15PromoBannerView | isImportant / isIterativeChatPush | B16@0:8 |
| _TtC17GRAspenAlderOcean19StoriesDiscoverView | configureWith: | v24@0:8@16 |
| _TtC17GRAspenAlderOcean19StoriesDiscoverView | showWithAnimated: | v20@0:8B16 |
| _TtC17GRAspenAlderOcean19StoriesDiscoverView | hideWithAnimated:animateCompletion: | v28@0:8B16@?20 |

The new adapters are experimental and opt-in per session. A call action is not executed when a requested confirmation cannot be presented. Visibility adapters call the host first and only affect UIView visibility; no modification of data-source indices, important banners, access controls, or layout sizes. Possible blank space is a known limitation. Static metadata and CI compilation do not establish device behavior. The native audio action availability provider was identified but must not be forced to return available: no music-download adapter is enabled.

## Media browser gesture
Main executable metadata: _TtC8EDFalcon26MediaBrowserPlayerControls declares layoutSubviews and handlePlayPauseButton with ABI v16@0:8. The runtime verifies both and the UIView superclass. The adapter installs a two-finger tap recognizer only in this media browser, calls the existing player action, and removes its recognizers when switched off. It does not implement the gesture in the separate music player. Device behavior remains unverified.

## Native call button visibility
The guarded `ChatController navigationItemDidUpdate` route is used after the original host method. Only standard UIBarButtonItem instances with known exact call target classes and selectors are eligible; custom views, primary actions, and menus remain untouched. The two toggles are independent and session-only. Buttons already hidden by the host are not claimed. A refresh of the chat navigation may be required. This is a partial, device-unverified adapter; no guarantee that the host constructs its call controls with standard bar items. Call confirmation remains separate.


## Stories visibility (revalidated from supplied IPA)
Main executable SHA-256 ac7be5ccca37347695620d69c035333455bb28b3566a76968162ceaed7027e36; independently parsed 27,411 Objective-C classes with zero parser failures.

| Class | Selector | ABI |
|---|---|---|
| StoryFeedPreviewViewController | viewDidLayoutSubviews / isTopLevelStoriesFeedController | v16@0:8 / B16@0:8 |
| StoryFeedPreviewModuleViewController | viewDidLayoutSubviews / isTopLevelStoriesFeedController | v16@0:8 / B16@0:8 |
| StoryFeedPreviewCell | setViewModel: / viewModel | v24@0:8@16 / @16@0:8 |
| StoryFeedPreviewCell | layoutSubviews / prepareForReuse | v16@0:8 |
| StoryFeedAvatarPreviewCell | layoutSubviews / prepareForReuse | v16@0:8 |
| StoryFeedCreateStoryItem | kind | q16@0:8 |

Only the exact top-level flag and exact create-story model are used; no enum guess, changes to data-source counts or removal of model objects. Visual space may remain. Runtime semantics and cell model type require device tests.

## Native link interactions
Rechecked own selectors: VKMMainController tabBarController:menuForItemAt:viewController: and tabBarController:contextMenuForItemAt:viewController: (@40@0:8@16q24@32); VKTextLinkHandler handleURL: (B24@0:8@16). Only actual UIMenu returns are augmented. Existing menu children are preserved. System browser choice is respected. No clipboard access during menu construction. Universal link resolution for this re-signed bundle and runtime behavior require device verification.


## Own typing and scoped interface controls
Rechecked the existing extracted 27,411-class metadata:
| Class | Selector | ABI |
|---|---|---|
| _TtC8EDFalcon15MessagesService | reportTypingWithTextLength:forPeer: | v32@0:8q16@24 |
| SideTransitionManager | initiateInteractiveSwipeToSideWithRecognizer: | v24@0:8@16 |
| SideTransitionManager | mainController | @16@0:8 |
| VKMMainController | leftCameraTransitionManager | @16@0:8 |
| _TtC8EDFalcon18PeerListBannerCell | layoutSubviews / prepareForReuse | v16@0:8 |
| _TtC8EDFalcon18MessagesBannerView | isImportant / isIterativeChatPush | B16@0:8 |

NoTyping is explicit opt-in and limited to positive-length reports of the user's own typing, preserving zero/negative reports, message sending and cancelActivity. Camera suppression requires exact manager identity from the main controller, a pan recognizer and an attached view in the main controller. The peer-banner adapter only hides the exact non-important push promotion view within the exact peer-list cell; it does not remove models or warnings. These are session-only prototypes, not device-verified. Screenshot listener metadata alone does not distinguish chat notifications from other screenshot functionality; no blanket screenshot listener suppression was installed.

## Chat screenshot subscriptions (experimental, partial)
The decrypted Hvosty 1.0.4 main image defines ViewScreenshotProtector (NSObject): subscribeForScreenshotNotificationsWithView: (v24@0:8@16), protectWithoutNotificationsWithView: (v24@0:8@16), and ChatController viewScreenshotProtector (@16@0:8). The opt-in NoSsDetection prototype checks the exact active chat, its actual protector identity and an attached descendant view, then delegates to the host's native withoutNotifications path. All other screenshot handling is untouched. Already registered observers and other screenshot paths are not affected. Metadata does NOT establish that the server receives no events or that the other person sees no notification. Device testing is required; this must not be presented as complete privacy protection.

## Stories banner safety correction
The prototype originally hid the root view of StoryFeedPreviewViewController when isTopLevelStoriesFeedController returned true. That could hide an entire stories page. The guard now requires an embedded parent, attached superview and compact size (height no more than 40% of window height, view width 20–110% of window width). Full-screen stories screens stay visible; unknown layouts fail closed. Pure C regression tests cover geometry and invalid values.

## Search and side menu (16 partial entries)
Verified from classes.json: DiscoverSearchResultsController tabsControlView (@16@0:8); DiscoverSearchLegoTabsView layoutSubviews (v16@0:8), itemsCount and selectedIndex (q16@0:8). The exact menu class oag5VNIFqXu8OnwwZ8VeSu4bzNH20e2Y owns tableView (@16@0:8), tableView:cellForRowAtIndexPath: (@32@0:8@16@24), viewDidLayoutSubviews (v16@0:8), tableView:didSelectRowAtIndexPath: (v32@0:8@16@24). SideMenuItemFactory exposes documents/bookmarks/qrScanner/support (@16@0:8), corroborating placement but not mutated. The adapter does not guess obfuscated model fields. Only scoped visible UI controls or cells are touched, with no index/count/model changes. Unknown or ambiguous search layouts leave all tabs unchanged; active tabs always remain visible. Exact Cyrillic and English labels are tested. Full layout collapse, alternative search UI and runtime behavior are not established.

## Typed feed-page filtering (experimental)
Local binary rechecked SHA256 ac7be5ccca37347695620d69c035333455bb28b3566a76968162ceaed7027e36 and KUCedar SHA256 3a1b498c27ea0c1d2feca3554c0d63fa891b5ea73cfd6796a4b566dddf2568b5. Verified own selectors: GAwXjI7NTU0JkDNUZhVbsxODxKHnonZ2 and q1bDrEOwlV2ELWoa75dZD2wu3E1TA1IT feedItemsWithData:startIndex:context: (@40@0:8@16q24@32); latter inherits pX6gnW2tvtePnkPLoS1JaSB02PXdFI1l. FeedItem feed and VKFeedLegacyBlock content (@16@0:8). Exact native VKFeedFriends / VKFeedAds and framework FeedClipsBlock / FeedVideosRecommendedBlock / VKFeedAdsBlock. Dedicated FeedRecommendedUsersBlockParser and FeedRecommendedMiniAppsBlockParser own itemFor: (@24@0:8@16); their successful output is tagged without changing return values. Only arrays containing exclusively exact FeedItem wrappers in the identified main-feed hierarchy are eligible. Unknown formats and pages that would become empty pass through. No raw network mutation, no parser nil substitution, no access restriction changes. Native pagination contract and actual result shape are not established by static metadata; runtime validation remains essential.

## Profile context actions and mini-app scope
Verified main-image _TtC12ADSierraMoss31ProfilePageHeaderViewController viewDidLayoutSubviews (v16@0:8), profilePhotoViewForTransition (@16@0:8); ProfilePhotoView model/profileButton and ProfilePhotoViewModel source (@16@0:8). Known derived classes ProfilePhotoViewWithStoriesBorder and ProfilePhotoViewModelWithStoriesBorder must inherit the same getter IMPs. Verified KUCedar image classes: VKUser uid/name/parsedPhoto/photo/online_info (@16@0:8), isHidden (B16@0:8); VKPhoto originalVariant (@16@0:8), hidden/isPlaceholderPhoto (B16@0:8); VKImageVariant src (@16@0:8); VKOnlineInfo visible/isOnlineMobile/isOnlineVKMe (B16@0:8). No new profile requests, no hidden-photo flags altered. Photo menu action opens exact loaded original HTTPS variant in SFSafariViewController only on user action; no banner route. Profile menu checks current user identity before action and preserves existing menu. No exact OS inference. All device-unverified. The mini-app parser initWithIsGames:session: (@28@0:8B16@20) now marks only non-game instances, avoiding a known shared-parser ambiguity.

## Post text / tab design / assistant UI and runtime audit
Rechecked actual extracted classes.json: _TtC14GEFrostMistral12PostTextView is UITextView and owns layoutSubviews (v16@0:8) and text (@16@0:8); VKMMainController owns isTabBarRedesignEnabled (B16@0:8); SuperappMenuViewController owns updateNavbarIconsWithIsAssistantEnabled: (v20@0:8B16). Partial UI-only adapters preserve native selection, other text views, other assistant routes and underlying native redesign flag. The other PostTextView owns native copy: and is not intercepted. The own-method runtime probe now compares Method identity against the superclass rather than allocating and scanning a method list on every call; it still validates exact ABI and required superclass, with local fixture tests. Feed mini-app init trampoline uses the correct Objective-C consumed-self/retained-result convention. Profile menu binding is refreshed when the avatar button is reused for a different visible user. None of this establishes native device behavior.

## Native tab configuration (partial)
Rechecked actual main image: VKMMainController viewDidAppear: (v20@0:8B16), viewDidLayoutSubviews (v16@0:8), viewControllers/currentItems/selectedViewController/dialogsController (@16@0:8), shouldSelectViewController: (B24@0:8@16), setSelectedViewController: (v24@0:8@16). MainTabBarItem item/controller (@16@0:8), isStub (B16@0:8); MainTabBarController root/statName (@16@0:8), isStub (B16@0:8); SEExtrasTabBarItem title/badgeValue (@16@0:8), setBadgeValue: (v24@0:8@16). The adapter verifies runtime types and unique current-controller identity, rather than assuming these getters return a particular shape. Startup uses one guarded native selection attempt; native deep-link behavior and initial appearance timing remain unknown. Badge only changes verified native presentation and retains the latest observed underlying value; no account or unread state changes. Device validation required.

## Visible and hidden main tabs (partial)
Rechecked current main-image metadata: VKMMainController owns setItems:animated: (v28@0:8@16B24), currentItems/selectedViewController/viewControllers (@16@0:8). MainTabBarItem and MainTabBarController own item/controller/root/statName and isStub getters as previously documented. Explicit configuration uses only existing exact objects; source count 1–6, unique native identity and selected root, no stubs. The native array must still match the captured identities; returned composition must match the requested identities. A native setItems:animated: call invalidates the snapshot, so no old account/controller objects are reapplied. The shared tab menu installation never opts into clipboard reads. Native selection/rebuild semantics and actual host behavior are still device-unverified.

## Feed post image
Rechecked original OrwellVK ru.lproj FeedPostAsImageDesc and supplied Hvosty Info.plist NSPhotoLibraryAddUsageDescription («Доступ нужен, чтобы сохранить фото записи в вашу галерею.»). The exact PostListTableViewCell owns contentView (@16@0:8); _TtC14GEFrostMistral12PostTextView owns layoutSubviews and text, as documented above. User action is gated by a complete visible cell, current cell/index/text, foreground and verified host. UIImage rendering is bounded to 8 megapixels; Photos uses add-only permission. Does not override screenshot/display protections. No claim of whole-post composition or device verification.

## Services widgets
Rechecked actual classes.json: _TtC17XBNorthReefZephyr20TopContentWidgetCell is UICollectionViewCell with own layoutSubviews/prepareForReuse (v16@0:8); VKSAShowcaseMenuViewController owns menuCollectionView (@16@0:8); SuperappMenuViewController owns menuViewController (@16@0:8). The adapter requires exact identities, current collection cell/index membership and verified owner relationship before hiding. Does not infer other widget models. Reuse and disabling restore original visibility/accessibility/interaction flags. Scope, empty slots and actual host behavior are device-unverified.

## Post text telemetry (DisableTracking)
Rechecked actual classes.json: _TtC14SNPrairieBrook24PostTextAnalyticsTracker inherits NSObject and owns didSelectText, didSelectAllText, didCopyText (each v16@0:8). The adapter additionally checks class image path against the main executable, enables all three routes only after successful installation, forwards every other event and subclasses, and disables on reset. It does not assert these callbacks are all network tracking; native behavior and coverage remain device-unverified.

## Repost text / legacy article context actions
Extracted additional framework CMGarnet from supplied IPA: UUID bdc065a8e69b3190b7ca2df141339475, SHA256 317e7df689cac60188a7a085e0b1b6d1b3df2d21006cc5e30d7b7989cbb5c4a7. TextKitLabel inherits UIView and owns text/expandFadeGradientLayer (@16@0:8). _TtC15NAGarnetRedwood14RepostTextView directly inherits TextKitLabel; _TtC15NAGarnetRedwood20RepostAttachmentView owns layoutSubviews (v16@0:8). _TtC21POWillowSaffronBeacon24PrimaryArticleLegacyView owns layoutSubviews/handleTap (v16@0:8). Exact native post cell membership and unchanged visible content are checked before actions; existing long press/menu interactions take priority. No assumption of the modern article view contract. Device validation remains required.

## Post translation
Reuses the verified _TtC14GEFrostMistral12PostTextView layout and text route. Only noneditable visible plain text, snapshot match and verified foreground presenter are eligible. Public SwiftUI Translation presentation is provided by AresTranslationBridge, with system language choice and no custom translation endpoint. The fixture checks the bridge's real hosting controller and invalid input, not a completed system translation. Native chat translation exists in metadata but its action context is not established; not hooked. Device validation and persistent language selection remain pending.

## Graffiti preview image
Rechecked actual classes.json: VKAPLegoGraffitiPreviewController inherits UIViewController and owns initWithImage:onSend: (@32@0:8@16@?24), alongside distinct initWithDoc:onSend:. The exact main-image initializer uses a consumed-self/retained-result C trampoline. Only eligible static UIImage inputs are resized, with a 1024px maximum and 4096px input bound, preserving alpha and aspect. Native callback identity and ordinary image routes unchanged. Fixture tests rendered UIImage dimensions and alpha; whether the actual upload uses the preview argument remains unverified.

## Loaded editable post photo export
Actual main-image metadata confirms two exact UIView subclasses bQkveoyeIZeAxp3KFfe7rFLvAunjUf0d and zVcEbVQLz7y83gP8YuDueMJZ7CvICODR, each owns layoutSubviews (v16@0:8), photo/photoImageView/contentImage/restrictedTitle (@16@0:8). VKPhoto in verified KUCedar owns can_edit/hidden/isPlaceholderPhoto/isGif/is_donut (B16@0:8), restriction/blur_mask (@16@0:8). The adapter requires the existing edit flag and absence of known restrictions, exact currently visible post cell, and identity of contentImage with displayed UIImageView.image. No file extraction, URL construction, access-flag changes or image capture of hidden views. Add-only Photos permission is explicit. Current image may be lower resolution than original; unknown UI routes and full upload/download semantics remain unverified.

Original photo file route uses the previously verified VKPhoto.originalVariant and VKImageVariant.src (@16@0:8) from KUCedar. Only native-editable, unrestricted current post photo; no URL guessing or modified flags. Ephemeral transfer rejects redirects/auth challenges, limits size and validates the real still-image file via ImageIO. Saves the original file, with current cell/photo/URL checks before transfer and Photos write. No actual network or device acceptance claimed.

## Editable still story export
Actual main metadata: StoryFeedContextMenuViewController inherits VKMController, owns viewDidLayoutSubviews (v16@0:8), viewWillDisappear: (v20@0:8B16), story/imageView (@16@0:8). KUCedar VKStory owns photo/video (@16@0:8), can_see/is_expired/is_deleted/is_promo/is_ads/is_restricted/is_one_time/is_best_friends_privacy/have_old_privacy/is_from_message/isReplyStoryMock/isNarrativeStory (B16@0:8). Uses exact model, current preview/image/URL identity and VKPhoto.can_edit plus prior photo guards. No story access flags or read states are changed. Only existing interactive UIImageView without competing menus/long press, shared original HTTPS transfer and Photos. Device behavior, native menu row, video and whole-story groups remain unverified.

## Own photo-story batch panel menu
Rechecked actual main classes.json: StoryFeedPreviewViewController and StoryFeedPreviewModuleViewController own panelView:menuForItemAtIndexPath: (@32@0:8@16@24), panelView/items (@16@0:8); StoryFeedViewStoryItem owns container/vkStory/storyOwnerId (@16@0:8), isMyStory/isBestFriendsPrivacy/isPromo/isDiscover (B16@0:8); ProfileStoriesContainer owns stories/uploadingStories (@16@0:8); StoryFeedPreviewCell owns viewModel (@16@0:8), StoryFeedAvatarPreviewCell directly inherits it; exact cJJUTdpjzNceZWPWpshJ8TMgtSexwgpw owns vkStory (@16@0:8). Adapter requires main-image identities, existing UIMenu return, exact current flat item and unique visible cell, own story, empty upload array, complete eligible container and unchanged identities. Getter return shapes are validated at runtime, not inferred. Other routes, video, and target host runtime remain unverified.

## Recommended creators visual route
Rechecked actual main classes.json: _TtC20GZJasperPebbleGarnet20AuthorsBlockListView and _TtC20GZJasperPebbleGarnet24BlockHeaderComponentView are UIView subclasses; the list owns layoutSubviews v16@0:8. PostListTableViewCell owns prepareForReuse v16@0:8 and contentView @16@0:8. NewsContainerViewController owns currentVisibleViewController @16@0:8; F25AnyFeedController inherits VKMController. Adapter requires exact main-image identities, current table cell, actual active feed ancestor, one list and exact adjacent header/title. No unrelated parent or model array modification; native reuse restores leased visibility. Runtime hierarchy/UILabel title and empty slots still require device verification.

## Native tab editor order and visibility
Uses only the previously documented native setItems:animated:, currentItems and selected root identity; no additional private selectors. The existing customization menu now presents a UIKit table editor with reorder controls, hide/show, reset and explicit Save/Cancel. The portable AresProjectTabOrder policy requires a complete permutation of original stable identities, no unknown/duplicate index, at most six visible items and the selected tab retained. Native external rebuilds invalidate the revision even if the native objects compare identical; changes after opening the editor or changes to the selected root fail closed. Native result and selected root are checked after applying; an unknown host result is not repeatedly mutated. Session-only; actual tab ordering, native persistence, selection preservation by the host and UI interaction need device acceptance.

## Local tab layout persistence (partial)
The editor stores only versioned stable statName identifiers and hidden identifiers in AresVK.TabLayout.v1 after the native result is confirmed. No host model/controller, account data or schema-2 JSON import/export change. The editor itself holds display strings and weak native object references; stale revisions and vanished objects are rejected. At initial verified active key-window appearance (or first foreground attachment), restoration is attempted at most once on an exact compatible native composition with the selected root attached and no modal or transition. If StartupTab is configured, wait for its existing attempt and require that its selected ID is actually current; otherwise require the native first controller. The layout must include exactly the current native identities and must not hide the selected item. Restore does not request another selected controller; unexpected post-apply results invalidate the session snapshot. Native rebuilds are not automatically overridden. Reset removes the local layout preference. This cannot establish that all pending deep links are absent, or that all initial host configurations permit safe restoration. Actual native UI and restart behavior remain unverified on device.

Creator visual lease now binds exact owner, list and header via weak references and identity markers. A layout callback outside the verified cell releases the old pair even when the prior cell no longer owns the views. Cell reuse and feature disable release remaining leases; repeated restore cannot affect a later lease. Identical native writes to leased values cannot be distinguished without broad setter hooks, which are not used. Real host hierarchy and empty-space behavior still need acceptance.

Peer-list banner lifecycle: exact existing PeerListBannerCell and MessagesBannerView routes now use an identity-scoped single-view lease, restored before native cell layout/reuse even when the child was moved or detached. A complete bounded subtree and non-important iterative-push classification are required before hiding; selected/highlighted cells and inactive scenes are skipped. Weak owner lifetime and original accessibility state are covered in the isolated UIKit fixture. Real host flag semantics/empty slot remain unverified.

Call-button visibility leases now track exact UIKit item identity with weak navigation owner and independent audio/video kind. Native navigation updates release previously leased items before original rendering even if removed or repurposed; only the exact active attached ChatController can acquire. No added private selectors; identical native writes cannot be distinguished. Fixture covers public UIKit objects, not actual VK call controls.

Feed parser output now uses an atomic policy generation and current installed-method ownership check before and after projection. Original page is returned if settings change or a relevant hook/getter no longer matches. No new private selectors or model mutations; real pagination remains unverified.

Feed parser markers now carry the policy generation, and reused results with conflicting exact parser observations remain unclassified by the marker. Native page/parser calls crossing a settings change do not apply the stale projection. Original return values and known typed models remain unchanged. Side menu records its last verified table via weak references, releases old leases before native layout and on changed table/data source. No private selectors added; current native semantics still require device verification.
