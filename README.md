# AresVK Core 0.4

Independent prototype for Hvosty 1.0.4 (29), com.hvosty.app. No OrwellVK executable, account credentials or decrypted IPA in this repository.

## Implemented in source
- Fail-closed feature eligibility, short Russian explanations, explicit unavailable status; exact-version, own-method ABI guards for experimental host adapters.
- Two-finger long press (1.2 s) opens native settings prototype; five category screens with subsections, contextual actions retained in the inventory rather than shown as duplicate switches, no feature search, native navigation and inherited tint; unavailable display option inside General. Exact host build UUID is now required in addition to version and build.
- Own settings only: JSON schema 1 import/export/reset, rejects unknown keys and oversized files; no host account settings touched.
- Manual HTTPS VK links in system Safari view; opt-in experimental tab context action (explicit clipboard read, Universal Links) and external text-link routing to the system browser; no silent clipboard reads. Opt-in AutoCheckCb uses iOS pasteboard pattern detection on launch and explicitly requests consent before inspecting a candidate link; the choice persists until reset. Device-unverified.
- Experimental direct audio download from an eligible native AudioActionNestedViewController download control: long-press action, verified VKAudio direct HTTPS URL, bounded download, temporary validated copy and native Files destination picker. No standalone library, import UI, player, HLS extraction or forced availability. Device-unverified; optional native download-button callback routing implemented for the same eligible direct files, preserving the original callback for all other cases. Other music routes remain planned.
- Opt-in typing status opt-out on the verified own-text route, left camera interactive swipe suppression, non-important peer-list push promotion hiding. Device-unverified, no global event suppression.
- Experimental chat-scoped screenshot notification subscription replacement using the host's own protectWithoutNotificationsWithView: path. Does not globally suppress captures, prototype retained; the full NoSsDetection feature is in the planned backlog and unverified on device.
- Opt-in BackgroundSupport prototype: bounded UIKit background execution for existing direct-audio downloads, defer Files picker until foreground, cancel on expiration. Not a persistent background transfer or video implementation.
- Manual and opt-in startup clearing of the shared Foundation response cache only, with usage readings. No app-directory deletion, saved files, draft or account cleanup. Full host media cache integration remains unverified.
- Experimental visual hiding of ten native search tabs and six native side-menu rows, with exact screen checks and RU/EN title matching. Preserves native model counts and selected search tab; may leave gaps. No account controls disabled. Device-unverified.
- Experimental feed-page filtering of recognized friends, mini-apps, clip collections, recommended videos and ad models. Original arrays are preserved, unknown/all-filtered pages pass through. New loads only; model shape, pagination and coverage require device validation.
- Experimental native profile avatar context actions for original visible photo, loaded name/ID and visible host platform information. Preserves native menu/tap; original image uses in-app Safari, exact device icon and profile-description placement remain unimplemented.
- Local diagnostic screen. No telemetry.

Inventory: 122 preliminary positions (61 planned, 46 partial entries, 10 excluded, 0 restricted, 5 local source). This is not a count of working independent host features. No runtime tests on iPhone yet. Excluded OLED, donations, credits UI, automatic likes. Upstream attribution remains in documentation: OrwellVK 1.2 by dvntm.

## Validation
`sh test-core.sh`: portable C tests (ASan/UBSan).
`sh test-local.sh`: Foundation-based macOS tests of preferences and URLs.
`sh build-ios.sh`: Apple SDK ARM64 dylib. CI checks architecture and publishes checksums.
A compiled dylib is not a verified IPA. Host adapters must be separately validated against exact class, selector, ABI and behavior. Never suppress native crashes globally. In-process hooks cannot be guaranteed to survive all native faults. Experimental settings entry, direct/invitation call confirmation, selected non-important chat promotion hiding, Stories Discover visibility, embedded compact stories banner with full-screen guard and create-story cell visibility, native call-button hiding and media-browser two-finger play/pause gesture adapters are implemented. Host feature switches are off by default and session-only except the explicitly persisted AutoCheckCb and AutoClearCache preferences; reset clears them. These are partial, device-unverified implementations. Direct-file music export is partial; general VK music downloading and other planned adapters are not claimed ready. See Docs/host_1.0.4_29.md. Device testing pending.
