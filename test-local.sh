#!/bin/sh
set -eu
cd "$(dirname "$0")"
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
xcrun --sdk macosx clang -fobjc-arc -Wall -Wextra -ISources -framework Foundation -framework CoreFoundation -framework UniformTypeIdentifiers -framework AVFoundation -framework CoreMedia -framework ImageIO -framework CoreGraphics Sources/AresPreferences.m Sources/AresLinks.m Sources/AresCategories.m Sources/AresAudioExportFile.m Sources/AresOggOpus.c Sources/AresDirectAudioPolicy.m Sources/AresCache.m Sources/AresVisibilityPolicy.m Sources/AresProfilePolicy.m Sources/AresPhotoFilePolicy.m Tests/test_photo_policy.m Sources/AresMethodPolicy.m Sources/AresTextPolicy.m Sources/AresTabPolicy.m Tests/test_runtime_policy.m Tests/test_local.m Tests/test_audio_export.m Sources/AresMediaOperationLease.m Tests/test_media_lease.m Sources/AresVideoFilePolicy.m Sources/AresVideoExportFile.m Tests/test_video_policy.m -o "$OUT/test-local"
"$OUT/test-local"

# Real HTTP traffic is confined to the separate test binary on macOS loopback.
xcrun --sdk macosx clang -fobjc-arc -Wall -Wextra -Wno-unused-parameter -ISources -framework Foundation -framework UniformTypeIdentifiers -framework ImageIO -framework CoreGraphics Sources/AresMediaTransport.m Sources/AresProfilePolicy.m Sources/AresPhotoFilePolicy.m Tests/test_media_loopback.m -o "$OUT/test-media-loopback"
python3 Tools/test_loopback.py "$OUT/test-media-loopback"

# Release metadata policy: no network or authentication in this test.
xcrun --sdk macosx clang -fobjc-arc -Wall -Wextra -ISources -framework Foundation -framework CoreFoundation Sources/AresReleasePolicy.m Tests/test_release_policy.m -o "$OUT/test-release-policy"
"$OUT/test-release-policy"
