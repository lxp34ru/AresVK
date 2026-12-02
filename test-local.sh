#!/bin/sh
set -eu
cd "$(dirname "$0")"
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
xcrun --sdk macosx clang -fobjc-arc -Wall -Wextra -ISources -framework Foundation -framework CoreFoundation -framework UniformTypeIdentifiers -framework AVFoundation -framework CoreMedia -framework ImageIO -framework CoreGraphics Sources/AresPreferences.m Sources/AresLinks.m Sources/AresCategories.m Sources/AresAudioExportFile.m Sources/AresOggOpus.c Sources/AresDirectAudioPolicy.m Sources/AresCache.m Sources/AresVisibilityPolicy.m Sources/AresProfilePolicy.m Sources/AresPhotoFilePolicy.m Tests/test_photo_policy.m Sources/AresMethodPolicy.m Sources/AresTextPolicy.m Sources/AresTabPolicy.m Tests/test_runtime_policy.m Tests/test_local.m Tests/test_audio_export.m Sources/AresMediaOperationLease.m Tests/test_media_lease.m Sources/AresVideoFilePolicy.m Sources/AresVideoExportFile.m Tests/test_video_policy.m -o "$OUT/test-local"
"$OUT/test-local"
