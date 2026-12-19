#!/bin/sh
# Build a standalone copy of the accountless Test Host and its AresVK dylib.
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo "usage: sh build-test-host.sh iphonesimulator|iphoneos output.app [AresVK.dylib]" >&2
    exit 2
fi
PLATFORM=$1
APP=$2
PREBUILT=${3-}
case "$APP" in /*) ;; *) APP="$PWD/$APP";; esac
case "$PREBUILT" in ''|/*) ;; *) PREBUILT="$PWD/$PREBUILT";; esac
cd "$(dirname "$0")"
case "$PLATFORM" in
    iphonesimulator)
        ARCH=$(uname -m)
        case "$ARCH" in arm64|x86_64) ;; *) echo "Unsupported simulator CPU: $ARCH" >&2; exit 2;; esac
        TARGET="$ARCH-apple-ios17.6-simulator"
        PLATFORM_ID=7
        PLIST_PLATFORM=iPhoneSimulator
        ;;
    iphoneos)
        ARCH=arm64
        TARGET=arm64-apple-ios17.6
        PLATFORM_ID=2
        PLIST_PLATFORM=iPhoneOS
        ;;
    *) echo "Unsupported SDK: $PLATFORM" >&2; exit 2;;
esac
case "$APP" in *.app) ;; *) echo "Output must be an .app bundle" >&2; exit 2;; esac
if [ -e "$APP" ] || [ -L "$APP" ]; then
    echo "Output already exists: $APP" >&2
    exit 2
fi
SDK=$(xcrun --sdk "$PLATFORM" --show-sdk-path)
PARENT=$(dirname "$APP")
mkdir -p "$PARENT"
STAGING=$(mktemp -d "$PARENT/.aresvk-fixture.XXXXXX")
trap 'rm -rf "$STAGING"' EXIT
BUNDLE="$STAGING/AresVKFixture.app"
mkdir -p "$BUNDLE/Frameworks"
LIBRARY="$BUNDLE/Frameworks/AresVK.dylib"
if [ -n "$PREBUILT" ]; then
    cp "$PREBUILT" "$LIBRARY"
else
    sh build-library.sh "$PLATFORM" "$TARGET" "$LIBRARY"
fi
verify_image() {
    PYTHONDONTWRITEBYTECODE=1 python3 - "$1" "$ARCH" "$PLATFORM_ID" "$2" <<'PY'
import pathlib, sys

sys.path.insert(0, 'Tools')
from ipa_preflight import ARM64, X86_64, slices

path, arch, platform, filetype = sys.argv[1:]
path = pathlib.Path(path)
with path.open('rb') as binary:
    images = slices(binary, path.stat().st_size)
cpu = {'arm64': ARM64, 'x86_64': X86_64}[arch]
if (not any(image['cpu'] == cpu for image in images)
        or any(image['platform'] != int(platform) or image['filetype'] != int(filetype)
               or image['platform_source'] != 'LC_BUILD_VERSION' for image in images)):
    raise SystemExit(f'Unexpected architecture, platform or file type in {path.name}: {images}')
PY
}
verify_image "$LIBRARY" 6
python3 - "$BUNDLE/Info.plist" "$PLIST_PLATFORM" <<'PY'
import pathlib, plistlib, sys

info = plistlib.loads(pathlib.Path('Tests/Simulator/Info.plist').read_bytes())
info['CFBundleSupportedPlatforms'] = [sys.argv[2]]
pathlib.Path(sys.argv[1]).write_bytes(plistlib.dumps(info))
PY
xcrun --sdk "$PLATFORM" clang -target "$TARGET" -isysroot "$SDK" \
    -fobjc-arc -Wall -Wextra -Wno-unused-parameter -ISources \
    -framework Foundation -framework UIKit -framework CoreGraphics -framework ImageIO -framework Photos -framework QuartzCore \
    "$LIBRARY" -Wl,-rpath,@executable_path/Frameworks \
    Tests/test_runtime_policy.m Tests/test_photo_policy.m Tests/test_audio_export.m Tests/test_video_policy.m Tests/test_media_lease.m \
    Tests/Simulator/Accountless.m Tests/Simulator/TestHost.m Tests/Simulator/PhotosFixture.m Tests/Simulator/FilesFixture.m Tests/Simulator/main.m \
    -o "$BUNDLE/AresVKFixture"
verify_image "$BUNDLE/AresVKFixture" 2
LINKS=$(xcrun otool -L "$BUNDLE/AresVKFixture")
printf '%s\n' "$LINKS"
if ! printf '%s\n' "$LINKS" | awk '$1 == "@rpath/AresVK.dylib" { seen++ } END { exit seen != 1 }'; then
    echo "Expected one AresVK dylib dependency" >&2
    exit 1
fi
if [ "$PLATFORM" = iphonesimulator ]; then
    codesign --force --sign - "$LIBRARY"
    codesign --force --sign - "$BUNDLE"
    codesign --verify --deep --strict "$BUNDLE"
fi
python3 -c 'import os, sys; os.rename(sys.argv[1], sys.argv[2])' "$BUNDLE" "$APP"
printf 'Built Test Host for %s (%s): %s\n' "$PLATFORM" "$ARCH" "$APP"
