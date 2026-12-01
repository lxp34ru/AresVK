# Hvosty 1.0.4 (29) — host mapping
Local inspection of the supplied main executable; SHA256 ac7be5ccca37347695620d69c035333455bb28b3566a76968162ceaed7027e36. Extracted copy hash verified against original IPA entry. Parsed 27,411 Objective-C class records from main executable (no parse failures in that class-list scan). Only factual class/selector/ABI metadata retained here, no binary or credentials.

| Class | Selector | ABI | Scope |
|---|---|---|---|
| _TtC14GEFrostMistral32UserSettingsScreenViewController | viewDidAppear: | v20@0:8B16 | Experimental settings navigation button; original called first |
| ChatController | callInviteViewController:didSelectStartCallForPeerId:userIds:video: | v44@0:8@16q24@32B40 | Partial call confirmation; audio/video distinguished by boolean |
| ChatController | actionHistoryDownloadPhotoWithCMID: | v24@0:8@16 | Native media action candidate, no hook |
| ChatController | actionHistoryDownloadVideoWithCMID: | v24@0:8@16 | Native media action candidate, no hook |
| ChatController | actionHistoryTranslateMessageWithCmid:peer:text: | v40@0:8q16q24@32 | Native translation candidate, no hook |
| ChatController | navigationItemDidUpdate | v16@0:8 | UI candidate, no hook |

Exact static method metadata does not establish semantic compatibility or runtime presence. Settings screen may use custom navigation, so the button can be absent; fallback gesture remains. Call callback covers only invitation flow and may not be used by every call route. Feature is off by default, activation is explicit and session-only. No claim of device verification. No authentication, access control, network or DRM modifications.

Main executable LC_UUID: 1fb9605646003aad97c14d93bdb85ebe. The source IPA and inspected executable SHA256 matched. Core 0.4 requires this UUID in addition to bundle ID and version.
