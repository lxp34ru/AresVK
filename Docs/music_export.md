# Music export: user-confirmed scope

The inventory records MusicDownload, DownloadAudio and DownloadViaChips as partial. These adapters require an eligible direct audio file and the verified Hvosty build. The interactive Test Host and production audio export share the system document-picker callback handling. The stand uses a generated WAV to verify Files Save, Cancel, the chosen destination, and cleanup. The native Hvosty track route requires physical verification.

Reference: OrwellVK 1.2 used a player/context action and document picker; old player class names are not reliable in Hvosty 1.0.4 (29). Preserve the interaction, not the old implementation. The user explicitly rejected the separate imported-audio library and standalone file import/export action.

Expected behavior: native track action → retrieve a completed audio file that the host permits exporting → native Files destination picker → copy, then discard staging. On cancellation or error, discard only the staging copy. Preserve the source and account data. No permanent AresVK audio collection, duplicate player, or standalone local import. Existing user files are not deleted by the change.

Implemented: AresAudioExportFile and AresPresentAuthorizedAudioExport, including validation, transient files and destination picker. The host track-action route and retrieval of an export-authorized file are not mapped. MusicDownload / DownloadAudio / DownloadViaChips remain planned. No fabricated selector, forced availability flag, DRM or subscription bypass. Static and macOS tests cannot establish host behavior.

For other OrwellVK features, retain the original placement (context action vs setting), map exact host classes and ABI, verify behavior, and avoid additional unrelated screens. No feature is considered implemented solely because a switch or support utility exists.


## Rechecked upstream reference and target binary
The supplied OrwellVK 1.2 cleanup package retains localization entries for MusicDownload (music saved to Files), DownloadViaChips (existing player download button also saves to Files), and DownloadAudio (context action). ImportedAudios belongs to the standalone collection, which is intentionally excluded. AudioDeleteConfirmation is a dialog message, not evidence of a separate feature.

Target metadata confirms:
- _TtC12OYGroveNorth23AudioContextMenuBuilder: buildTrackContextMenuWithAudio:session:playlistIden:actionContext:blockId:downloadAudioModelActionProvider:persistAudioModelActionProvider:shareContextMenuActionProvider:menuDelegate:sleepTimerService:audioRoutingService:uiEventsHandler:playbackSettingsUIEventsHandler:kidsRestrictionStatusProvider:kbhService:audioRestrictionPopupAnalytics:completion: (v152@0:8@16@24@32@40@48@56@64@72@80@88@96@104@112@120@128@136@?144).
- AudioActionNestedViewController: audio, downloadButton, onDownload; downloadEnabled is B16@0:8. Availability is not modified.
- _TtC12OYGroveNorth45DownloadNestedAudioActionAvailabilityProvider: isAvailableWithCompletion: (v24@0:8@?16).
- _TtC12OYGroveNorth25DownloadNestedAudioAction: handleWithContext: (v24@0:8@16).
- OVAudioDownloadAction and clip/editor classes: bmAudioDownloader:finishedLoadingAudio:toLocalUrl: (v40@0:8@16@24@32).

The existence of a playback/offline or editor file does not establish entitlement to export a regular music track. The context-menu completion block's semantic contract also remains unverified. These are candidates, not an installed download hook.


## Direct-file native prototype
The supplied KUCedar.framework/KUCedar defines VKAudio (UUID f98257a7-47f3-35d5-84bf-1b90c447cb59; SHA256 3a1b498c27ea0c1d2feca3554c0d63fa891b5ea73cfd6796a4b566dddf2568b5).
Verified own methods: url, title, performer (@16@0:8), is_content_restricted, deleted (B16@0:8). The native AudioActionNestedViewController declares viewDidLoad (v16@0:8), audio and downloadButton (@16@0:8), downloadEnabled (B16@0:8).
The opt-in MusicDownload adapter adds a long-press context action to an eligible existing UIControl only when it has no existing context menu. Normal native tap and permission checks are untouched. It reads the exact model and requires native downloadEnabled, no content restriction/deletion, and a direct HTTPS audio-file URL. No credentials, cookie store, redirect following, HLS parsing, keys, or cached playback extraction. The downloaded file is size/format checked and copied through the system Files picker. User should export only audio they have permission to save. Cancellation removes temporary copies. No library or extra player. MusicDownload / DownloadAudio are now partial; DownloadViaChips (normal player button), other menu routes and HLS are still planned. The ability to export ordinary VK catalog tracks is not established by static metadata. No iPhone runtime validation yet.

## Native button callback adapter
Rechecked actual main-image class metadata: onDownload is @?16@0:8 (block getter), setOnDownload: is v24@0:8@?16 and executeBlock: is v24@0:8@?16. The DownloadViaChips prototype intercepts executeBlock: only when the callback object is identical to the native onDownload block, the exact controller is visible and the existing MusicDownload eligibility checks pass. It never directly invokes or guesses the signature of a private block. AresStartDirectAudioDownload now reports whether its session was accepted so the original action is preserved when it cannot start. Enabling DownloadViaChips also enables MusicDownload; disabling MusicDownload disables the subordinate option. Actual button-to-executeBlock: flow and identity are unverified on device; no claim that all player buttons or HLS tracks are supported. No standalone library is added.

## BackgroundSupport (partial)
The opt-in setting requests the iOS finite background execution allowance for an explicit direct-audio transfer. It is not a background URLSession and does not promise continuation after process termination. The allowance ends on completion, failure, cancellation or expiration. If an eligible transfer completes while inactive, a temporary file remains associated with the existing screen until foreground activation; the Files picker is never presented in the background. Disabling the feature cancels a deferred export and ends any active allowance. No video path is implemented. Device validation remains required.

## Transfer stability and staging budget
One active explicit download at a time. Known response lengths are checked against available temporary storage for two copies plus 32 MiB reserve, and the staging copy checks capacity again. Unknown capacity is not treated as a measured value; file-system errors still abort safely. Progress updates are limited to four per second (plus final completion). A single fresh retry on transient timeout/lost connection/no network/connect failure is allowed only while active, with no redirects, credentials or retry of policy/authentication failures. Old task callbacks are ignored. Without BackgroundSupport the transfer is cancelled on entering background. Existing native context actions are preserved, stale/reused controls and conflicting gestures are rejected. The actual host and network routes remain unverified; this is not support for streaming or restricted tracks.

## Rolling transfer storage checks
The download uses the validated source URL and requires the HTTP response URL to equal it, in addition to the existing MIME, status and length restrictions. Reject non-regular/symlink staging files. The shared portable transfer budget accounts for bytes already written, remaining known bytes and a complete staging copy, plus a 32 MiB reserve. For unknown lengths it reserves space for the observed bytes and resamples available space at most once per second; a final capacity check runs before moving the completed file, and the export stage checks again. Unknown capacity is still handled by filesystem errors rather than a fabricated measurement. No change to native eligibility, rights or picker placement. Foundation response-source tests added; actual host and network behavior require Apple CI/device validation.

Audio and photo transports share the transient retry policy (AresMediaRetryPolicy.h). A retry is permitted only after the first actual attempt, while active, with no policy failure and no accepted file. The existing audio route retains its original single-retry behavior. Shared Foundation regression assertions cover the error categories and retry gate matrix; Apple CI remains necessary.

Shared audio preparation: explicit music/voice/clip kind, mandatory live eligibility callback; music captures weak native model/controller and exact URL. Recheck before retry, foreground transfer, and just before Files picker after staging. Voice and clip audio entry points remain unbound to native menus, use only direct authorized audio URLs and foreground transfer; voice max 64 MiB, other kinds 512 MiB. Identity encoding, no partial Content-Range, exact declared length. No extraction of protected streams or new library/player. Actual host and Files lifecycle remain unverified.

Audio and video share the same bounded descriptor-copy routine, with per-kind staging limit, private directories, source mutation check and cancellation between chunks. Pending audio staging is cancellable on reset/background; a presented Files picker remains user-controlled. Generated multi-chunk WAV tests exercise all three kinds and cancellation/growth rejection. Native voice and clip audio adapter contracts remain unverified.

Direct audio, photo batch and local/remote video exports now acquire one shared media reservation on main, released after cleanup/dismissal. This prevents competing AresVK transfer dialogs and concurrent staging budgets across those routes. Native VK downloads and other unrelated native UI are not controlled. No new user setting.

Voice-specific staging can validate and preserve ordinary single-stream Ogg Opus files independently of AVAudioPlayer's decoder. Portable bounded checks cover CRC, headers, packet framing, stream identity and completion. This is structural validation, not full decoding or a playback promise; other audio kinds retain existing decoder checks. Native voice adapter still unbound.

Common strict HTTPS request/session construction is shared by direct photo/audio/video. A separate local macOS HTTP fixture exercises real NSURLSession download callbacks and policy rejection without a VK account; the production request builder rejects the loopback HTTP URL. Actual native transfer integration and TLS endpoint behavior remain unverified.

Local audio/video staging now shares portable POSIX bounded-copy core with source identity/size/mtime/ctime checks before and after copy and exclusive file creation. Failed or cancelled copies are removed inside the owned private directory; existing destinations are never overwritten. Actual filesystem tests pass with ASan/UBSan on Linux; Apple build remains required. Network transfer limit enforcement is unchanged.

Shared streaming transport replaces callback-after-write download tasks for direct audio, photo and video. Incoming bytes are bounded before filesystem writes, with a private temporary directory and no partial-file delivery. Original permission checks, MIME/format validation and user-selected export remain. Real macOS loopback tests now target the shared transport and include oversized declared and unknown-length/chunked responses; new CI required.
