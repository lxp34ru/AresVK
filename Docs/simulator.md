# Isolated iOS Simulator validation
The Hvosty device IPA cannot simply run in iOS Simulator. The fixture has a separate bundle identifier, org.aresvk.fixture, and includes all production source translation units without changing the production UUID, version or bundle guard. A mock class with the same name as a native controller is intentionally rejected by the guard.

Run sh test-simulator.sh on macOS with Xcode and an installed iOS Simulator runtime at least 17.6. A disposable iPhone simulator is created, preferring iPhone 14 Pro Max if supported, then booted, installed, launched and deleted. The app writes a JSON result only after all assertions pass. The script prints the selected runtime/device and the report. Exit 77 explicitly means a compatible runtime is missing; a build, boot, launch or assertion failure is not a pass.

Coverage: native UIKit scene and navigation setup, production wrong-host rejection across adapter families, no mutation of a mock matching class, runtime own-method and ABI lookup, menu-child preservation, text reuse rejection, search/feed invariants. The fixtures do not emulate the real VK account, network, private class semantics, media service or production host interactions. This validates only the stated isolated scenarios. Device-specific behavior still requires a physical iPhone and the authorized host build.

The CI workflow runs the fixture after ARM64 compilation and explicitly records PASS or SKIPPED. It never uses a simulated result as proof that the original VK app works.
