# Hvosty device assembly

`Tools/package_authorized_host.py` combines the exact user-supplied Hvosty 1.0.4 (29) IPA with a separately checked AresVK library. It accepts only the recorded main SHA256, bundle identity, native UUID/platform contracts and a thin ARM64 iOS AresVK dylib whose SHA256 the caller supplies from the build receipt. It refuses an existing output, an already modified AresVK input, encrypted main image, symbolic/unsafe archive entries, malformed load commands or insufficient zero header padding.

The tool adds one direct `@rpath/AresVK.dylib` load and, only if missing, a Frameworks runpath. It preserves all existing load commands, UUIDs, platform flags and file-data offsets; it does not relocate code or change access/capture/authentication behavior. All other archive entries are copied, and Info.plist/bundle identifiers are retained. The independent `ipa_preflight.py device-assembled` gate then requires exactly one embedded library, direct linkage, compatible images and the expected library hash.

The assembly **requires legitimate re-signing** before physical installation. Existing signature records become stale when the executable changes; this tool neither replaces them nor validates a signature or provisioning profile. Use the authorized signing setup for this exact bundle and reverify the final signed library hash/package, because signing changes bytes. No jailbreak or signature-validation workaround is provided. A device assembly/preflight PASS is not a successful installation or launch. Full-app Simulator acceptance is still blocked by device-only executable dependencies.

Example, using paths and SHA values from the same checked build:

```sh
python3 Tools/package_authorized_host.py original.ipa AresVK.dylib Hvosty-AresVK-requires-signing.ipa \
  --expected-dylib-sha256 CHECKED_LIBRARY_SHA256 --source-revision CHECKED_SOURCE_COMMIT \
  > assembly-receipt.json
```

Keep the IPA and its receipt local; do not commit or upload the supplied closed application. The receipt records the original/patched main hashes, embedded library/package hashes, native preflight and explicitly unrun signing/device stages. Tests in `Tests/test_package_authorized_host.py` use synthetic Mach-O data to exercise command/data/UUID preservation, existing runpaths, malformed/insufficient padding, encryption rejection and input/output preservation. They do not execute Hvosty.

Local checked assembly on 2026-12-21 uses production source `67dc1aea0192ee4fe881812c858c2622faa2c5bd`, library SHA256 `4ead39e86634579eaca68fdfc365a598e97fc501b43c08bf83c25d27da9075ec` from successful native-policy/ARM64 [50798599768](https://github.com/lxp34ru/AresVK/actions/runs/50798599768). Assembled IPA SHA256: `c589e74b60b89ef0fb1809b692c0d7ba10089dc63412b3a87b448df0f880fb17`. **Signature validation and device launch: NOT RUN.** The current test/packaging-only follow-ups leave production Sources identical to that checked library's source.

The user signs with an Apple Developer certificate on the iPhone itself. Import this test IPA into that existing signer and preserve bundle ID `com.hvosty.app` and the target version/build. No PC signer was configured. The latest full fixture run still reproduces an intermittent Files browser close failure after its verified native Save callback; this known issue is open and the test IPA is supplied for inspection, not as a completed release.
