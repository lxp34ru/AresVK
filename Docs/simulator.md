# Isolated iOS Simulator validation
The Hvosty device IPA cannot simply run in iOS Simulator. The fixture has a separate bundle identifier, org.aresvk.fixture, and includes all production source translation units without changing the production UUID, version or bundle guard. A mock class with the same name as a native controller is intentionally rejected by the guard.

Run sh test-simulator.sh on macOS with Xcode and an installed iOS Simulator runtime at least 17.6. A disposable iPhone simulator is created, preferring iPhone 14 Pro Max if supported, then booted, installed, launched and deleted. The app writes a JSON result only after all assertions pass. The script prints the selected runtime/device and the report. Exit 77 explicitly means a compatible runtime is missing; a build, boot, launch or assertion failure is not a pass.

Coverage: native UIKit scene and navigation setup, production wrong-host rejection across adapter families, no mutation of a mock matching class, runtime own-method and ABI lookup, menu-child preservation, text reuse rejection, search/feed invariants. The fixtures do not emulate the real VK account, network, private class semantics, media service or production host interactions. This validates only the stated isolated scenarios. Device-specific behavior still requires a physical iPhone and the authorized host build.

The CI workflow runs the fixture after ARM64 compilation and explicitly records PASS or SKIPPED. It never uses a simulated result as proof that the original VK app works.

## Full application acceptance — required by user
The original supplied Hvosty 1.0.4 (29) IPA was inspected locally (read-only): 85 detected Mach-O images; 83 slices explicitly declare platform 2 (iPhoneOS), two have no LC_BUILD_VERSION platform, and zero verified ARM64 iOS Simulator slices (platform 7). The main executable is ARM64 platform 2. Thus this exact IPA cannot be natively installed and run on iOS Simulator. The decrypted state and CPU architecture alone do not change the target platform. No source or binary is uploaded to CI. Do not patch platform flags or disable the verified-host gate to manufacture a simulator pass.

Run python3 Tools/ipa_preflight.py <local IPA> --arch arm64 for the read-only compatibility check. A compatible build must include the main app, dependencies, extensions and AresVK library compiled for the simulator. The report is a platform-only check, not a launch, signature or functionality test. Unknown platform is treated as incompatible. A compatible authorized host build would have its own exact reviewed UUID and ABI manifest, distinct from the existing device guard; this is not available in the supplied device IPA.

The fixture is strengthened to load a separately built simulator AresVK.dylib through @rpath, with dyld image identity assertion, rather than statically compiling production code into its executable. It remains a separate fixture with wrong-host rejection. It does NOT validate real host behavior.

Final acceptance must distinguish:
1. Complete simulator fixture: separately built library loaded, policy/runtime/lifecycle checks and relevant UI scenarios.
2. Full assembled authorized Hvosty + AresVK simulator build: platform preflight, actual installation/launch, all agreed feature scenarios on a test account, interaction and persistence tests, crash/performance capture. Currently BLOCKED by missing compatible host and dependencies. Record as blocked, not PASS; if a compatible build becomes available, perform these tests before promoting simulator readiness.
3. Device build: actual authorized IPA installation, cold/warm launch, all feature scenarios, network and media tests on the physical target iPhone. Device-specific validation remains mandatory even if step 2 succeeds. Do not equate any previous fixture or a compile result with either full-app stage.

Additional regression coverage: two distinct process launches of the separately linked fixture, each required to produce a fresh unique report. The shared AresInstallIMP primitive is exercised on an isolated test-owned class, including 1,000 enable/disable iterations, exact receiver/subclass forwarding, mismatched original IMP rejection and restoration. This positive installation test does not enable any private host adapter or relax the host guard.
