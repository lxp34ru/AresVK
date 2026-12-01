# Music export: user-confirmed scope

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
