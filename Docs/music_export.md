# Music export: user-confirmed scope

Reference: OrwellVK 1.2 used a player/context action and document picker; old player class names are not reliable in Hvosty 1.0.4 (29). Preserve the interaction, not the old implementation. The user explicitly rejected the separate imported-audio library and standalone file import/export action.

Expected behavior: native track action → retrieve a completed audio file that the host permits exporting → native Files destination picker → copy, then discard staging. On cancellation or error, discard only the staging copy. Preserve the source and account data. No permanent AresVK audio collection, duplicate player, or standalone local import. Existing user files are not deleted by the change.

Implemented: AresAudioExportFile and AresPresentAuthorizedAudioExport, including validation, transient files and destination picker. The host track-action route and retrieval of an export-authorized file are not mapped. MusicDownload / DownloadAudio / DownloadViaChips remain planned. No fabricated selector, forced availability flag, DRM or subscription bypass. Static and macOS tests cannot establish host behavior.

For other OrwellVK features, retain the original placement (context action vs setting), map exact host classes and ABI, verify behavior, and avoid additional unrelated screens. No feature is considered implemented solely because a switch or support utility exists.
