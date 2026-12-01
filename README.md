# AresVK Core 0.2

Independent prototype for Hvosty 1.0.4 (29), com.hvosty.app. No OrwellVK executable, account credentials or decrypted IPA in this repository.

## Implemented in source
- Fail-closed feature eligibility, short Russian explanations, explicit unavailable status; no host-specific hooks yet.
- Two-finger long press (1.2 s) opens native settings prototype; searchable grouped catalog, option to hide unavailable entries.
- Own settings only: JSON schema 1 import/export/reset, rejects unknown keys and oversized files; no host account settings touched.
- Manual HTTPS VK links in system Safari view; no silent clipboard reads or automatic redirects.
- Local user-selected audio export via document picker. Not a VK track downloader.
- Local diagnostic screen. No telemetry.

Inventory: 122 preliminary positions (105 planned, 7 excluded, 4 restricted, 6 local source). This is not a count of working independent host features. No runtime tests on iPhone yet. Excluded OLED, donations, credits UI, automatic likes. Upstream attribution remains in documentation: OrwellVK 1.2 by dvntm.

## Validation
`sh test-core.sh`: portable C tests (ASan/UBSan).
`sh test-local.sh`: Foundation-based macOS tests of preferences and URLs.
`sh build-ios.sh`: Apple SDK ARM64 dylib. CI checks architecture and publishes checksums.
A compiled dylib is not a verified IPA. Host adapters must be separately validated against exact class, selector, ABI and behavior. Never suppress native crashes globally. In-process hooks cannot be guaranteed to survive all native faults. No host adapter is active in this version.
