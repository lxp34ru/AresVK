# Isolated iOS Simulator validation
The Hvosty device IPA cannot simply run in iOS Simulator. The fixture has a separate bundle identifier, org.aresvk.fixture, and includes all production source translation units without changing the production UUID, version or bundle guard. A mock class with the same name as a native controller is intentionally rejected by the guard.

Run sh test-simulator.sh on macOS with Xcode and an installed iOS Simulator runtime at least 17.6. A disposable iPhone simulator is created, preferring iPhone 14 Pro Max if supported, then booted, installed, launched and deleted. The app writes a JSON result only after all assertions pass. The script prints the selected runtime/device and the report. Exit 77 explicitly means a compatible runtime is missing; a build, boot, launch or assertion failure is not a pass.

Coverage: native UIKit scene and navigation setup, production wrong-host rejection across adapter families, no mutation of a mock matching class, runtime own-method and ABI lookup, menu-child preservation, text reuse rejection, search/feed invariants. The fixtures do not emulate the real VK account, network, private class semantics, media service or production host interactions. This validates only the stated isolated scenarios. Device-specific behavior still requires a physical iPhone and the authorized host build.

The CI workflow runs the fixture after ARM64 compilation and explicitly records PASS or SKIPPED. It never uses a simulated result as proof that the original VK app works.

## Full application acceptance — required by user
Read-only inspection of the original Hvosty 1.0.4 (29) IPA found 85 device images and zero ARM64 iOS Simulator slices (platform 7). The main executable and 82 other images declare platform 2 in `LC_BUILD_VERSION`. `VKOpus` and `WebM` are ARM64 and use `LC_VERSION_MIN_IPHONEOS`, which Apple dyld maps to the device platform. Full simulator acceptance requires an authorized build that contains simulator slices for the app and each executable dependency. [Apple dyld platform handling](https://github.com/apple-oss-distributions/dyld/blob/main/mach_o/UnsafeHeader.cpp#L1144-L1169)

Run python3 Tools/ipa_preflight.py <local IPA> --arch arm64 for the read-only compatibility check. A compatible build must include the main app, dependencies, extensions and AresVK library compiled for the simulator. The report is a platform-only check, not a launch, signature or functionality test. Unknown platform is treated as incompatible. A compatible authorized host build would have its own exact reviewed UUID and ABI manifest, distinct from the existing device guard; this is not available in the supplied device IPA.

The fixture is strengthened to load a separately built simulator AresVK.dylib through @rpath, with dyld image identity assertion, rather than statically compiling production code into its executable. It remains a separate fixture with wrong-host rejection. It does NOT validate real host behavior.

Final acceptance must distinguish:
1. Complete simulator fixture: separately built library loaded, policy/runtime/lifecycle checks and relevant UI scenarios.
2. Full assembled authorized Hvosty + AresVK simulator build: platform preflight, actual installation/launch, all agreed feature scenarios on a test account, interaction and persistence tests, crash/performance capture. Currently BLOCKED by missing compatible host and dependencies. Record as blocked, not PASS; if a compatible build becomes available, perform these tests before promoting simulator readiness.
3. Device build: actual authorized IPA installation, cold/warm launch, all feature scenarios, network and media tests on the physical target iPhone. Device-specific validation remains mandatory even if step 2 succeeds. Do not equate any previous fixture or a compile result with either full-app stage.

Additional regression coverage: two distinct process launches of the separately linked fixture, each required to produce a fresh unique report. The shared AresInstallIMP primitive is exercised on an isolated test-owned class, including 1,000 enable/disable iterations, exact receiver/subclass forwarding, mismatched original IMP rejection and restoration. This positive installation test does not enable any private host adapter or relax the host guard.

## Additional preflight regression coverage
The platform check also requires each discovered nested `.app`, `.appex`, `.framework` or `.xpc` bundle to contain a readable root Info.plist and its declared Mach-O executable. Resource-only `.bundle` directories are excluded. This is intentionally conservative for iOS bundle layouts; other layouts remain unsupported rather than being marked compatible. Malformed or missing manifests and missing/non-Mach-O declared binaries are listed in `nested_bundle_issues`; overlapping fat slices are rejected. No files are modified. A structural/platform PASS still does not establish code signing, dylib linkage, host identity or actual app launch.

## Account-free fixture scenarios
The same separately built dylib is linked to a test-owned UIKit tab controller and generated media tests. Tests/Simulator/Accountless.m is compiled only into the fixture executable, never into AresVK.dylib. The public UIKit driver projects the production stable-ID layout policy onto synthetic native tabs, validates selected object identity, hidden-tab return and native-order reset, and rejects invalid or changed source layouts without mutation. The driver explicitly preserves selection; it does not exercise the private VK setItems:animated: hook. A dedicated fixture-only defaults suite stores the layout and first launch ID in the first process; the second must observe the exact settings and marker, then reset them. The launcher passes explicit phases and requires matching reports and six named account-free scenarios, not only different random UUIDs.

Generated PNG/WAV tests reuse the existing PhotoPolicy and AudioExport tests against the simulator dylib (format validation, byte/count limits, temporary copies and cleanup). Synthetic NSHTTPURLResponse/NSError objects cover successful and denied HTTP status, retry and cancellation policy. No actual network transfer, live VK request, login, Photos write or Files picker is exercised by these new scenarios. Production host guard remains unchanged and is asserted false. A real account is not needed for this fixture; full host and server-dependent feature acceptance remains separate.

The account-free fixture also executes the generated H264 video policy and temporary staging tests using the simulator dylib on a background queue. Report requires the named video scenario in both fresh launches. It checks the generated movie and rejection paths, exact copy bytes, independent owned directories and cleanup, not real VK download, Photos or Files UI.

Generated H264 staging tests include deterministic cancellation before copy and during the first copy callback, verifying original preservation and cleanup. The fixture also asserts the production Photos entry point rejects a wrong host without evaluating its eligibility callback or presenting permission. This does not exercise a real Photos transaction or the private VK integration.

Account-free UIKit paired visibility lease scenario checks the actual shared library helper on test-owned views, including mixed prior state, reparenting, detach, ownership conflict, repeated restore and new-lease isolation. No production host guard changes; it does not exercise the private creator-list adapter or native feed layout.

Single visibility lease scenario covers UIKit table cells, multiple leases, reparent/detach, original native-hidden state, accessibility restoration, weak owner destruction, stale restore and conflicts. The tested shared helper is production code; private promotion classification and real host rendering are not exercised.

Bar-item visibility fixture uses actual UINavigationItem/UIBarButtonItem and shared AresBarItemLease; verifies separate kinds, changed target action, movement/removal, old lease isolation, native-hidden preservation and custom item rejection. No real VK call is made and no native host check is relaxed.

Existing generated WAV scenario now includes multi-chunk copy for all three audio kinds, exact bytes, pre/mid-copy cancellation, source growth and invalid-kind rejection, and temporary directory cleanup. Tests exercise the shared bounded copy also used by video. No actual Files picker or VK request.

Menu reuse scenario uses real UIKit cell, identity lease and the shared current-label predicate: replacing a hidden Files row with Support rejects suppression and restores visibility. Fixture does not execute the private table delegate or alter real host data.

Additional account-free media reservation case uses the actual shared library coordinator (contending acquisitions, stale release, deallocation, off-main rejection). Generated-photo tests add compressed/partial/length rejection. No actual network transfer or Photos write is made in this fixture.

Existing audio staging scenario includes a real generated 728-byte mono Ogg Opus sample as .ogg/.opus, exact copied bytes and corrupt CRC rejection. Portable C tests cover synthetic malformed containers; no VK media or actual Files export.

The macOS test-local suite now also runs a separate real NSURLSession loopback HTTP fixture. It is not part of the simulator's private host flow, and does not change the production HTTPS-only builder. See Tools/test_loopback.py and Tests/test_media_loopback.m.

Extended Test Host first stage: six public UIKit synthetic screens, test-owned models, UIControl events and shared production policy calls, plus 20 repeated navigation cycles and settings JSON roundtrip. Both launch reports must contain test_host scope, exact six screens, allowed/denied counts and unchanged host guard. Test-only source is linked into the app, not the dylib. No actual private Hvosty adapter invocation, real Photos write, Files picker or XCUITest yet. See test_host_spec.md.

Real simulator Photos fixture added: simctl grants photos-add for first process and revokes before second; two generated PNG files validated by production ImageIO policy and imported via actual PHAssetCreationRequest addResource, source bytes checked, temp root removed. The denied process verifies add-only authorization is unavailable and submits zero requests. The disposable device/library is deleted by the existing cleanup. No read authorization, actual VK or production guard changes. Current CI required; no Files/XCUITest claim.

Files fixture uses the actual production picker constructor and staged WAV, presents and programmatically dismisses the system UIDocumentPickerViewController, checks original/staged bytes then discards and rejects the discarded file. User-driven Files acceptance is exercised by XCUITest. CI records the `simctl launch` acknowledgement, redirects process stdout/stderr, and records an atomic phase marker from entry to `main` onward. Both launch reports require the Files fixture result.

XCUITest uses test-ui.sh and a deterministic disposable project generated by Tools/generate_ui_project.py, with the same separately built simulator dylib and actual test host sources. It launches --ares-interactive, performs accessibility-driven taps, checks real Home/background/foreground and cold relaunch persistence, media permission actions and two native Files Cancel flows. The normal in-process two-launch regression suite remains mandatory. CI uploads xcresult on failure or success. Real Files save and actual Hvosty remain separate.

`sh test-simulator.sh --regression-only` and `--ui-only` run separate fresh simulator devices; default `both` retains the combined local run. The workflow runs UI even after regression failure (unless cancelled), keeps the overall failed status, and preserves console, phase, result and targeted Files diagnostics in `build/ui-test-results`. No runtime is a blocked run, not acceptance. Reports remain synthetic host evidence only.

## Standalone Test Host app bundles

Build the standalone app with `sh build-test-host.sh iphonesimulator build/test-host-simulator/AresVKFixture.app`. Its normal launch opens the interactive screens without a launch argument. The `--ares-interactive` argument remains available. The regression launcher passes explicit phases and verifies the app opens in a separate process for each phase. `sh test-simulator.sh --regression-only build/test-host-simulator/AresVKFixture.app` runs those tests against the same bundle packaged by CI. The UI project then uses that bundle's independently built library.

The Simulator artifact includes the signed-for-Simulator `.app` in a ZIP plus its SHA256 and commit. Unpack it on a Mac with a compatible iOS Simulator runtime, then install and launch it with `xcrun simctl install booted /path/to/AresVKFixture.app` and `xcrun simctl launch booted org.aresvk.fixture`. The two-launch report records the actual simulator environment.

The iPhone Debug artifact uses `sh build-test-host.sh iphoneos build/test-host-iphoneos/AresVKFixture.app build/AresVK.dylib`. It contains the synthetic Test Host and the same ARM64 device library published by that run. It requires Apple development signing for physical installation. Physical Hvosty acceptance has its own identity checks and procedure. [Device acceptance](device_acceptance.md)
