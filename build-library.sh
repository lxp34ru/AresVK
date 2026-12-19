#!/bin/sh
# Common device/simulator library build. Swift supplies public Translation UI
# and bounded reflection of the verified native voice model.
set -eu
cd "$(dirname "$0")"
PLATFORM=$1
TARGET=$2
OUTPUT=$3
SDK=$(xcrun --sdk "$PLATFORM" --show-sdk-path)
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
mkdir -p "$(dirname "$OUTPUT")"
for SOURCE in Sources/*.c Sources/*.m; do
    NAME=$(basename "$SOURCE")
    if [ "$NAME" = "$SOURCE" ]; then exit 1; fi
    if [ "$SOURCE" != "Sources/*.c" ] && [ "$SOURCE" != "Sources/*.m" ]; then
        case "$SOURCE" in
            *.m) ARC=-fobjc-arc ;;
            *) ARC= ;;
        esac
        xcrun --sdk "$PLATFORM" clang -target "$TARGET" -isysroot "$SDK" \
            $ARC -Wall -Wextra -Wno-unused-parameter -ISources \
            -c "$SOURCE" -o "$OUT/$NAME.o"
    fi
done
# Swift driver supplies the target's Swift runtime search paths and links
# Swift autolink entries rather than hard-coding toolchain-specific paths.
xcrun --sdk "$PLATFORM" swiftc -target "$TARGET" -sdk "$SDK" \
    -parse-as-library -emit-library -module-name AresVKTranslation \
    Sources/AresTranslationBridge.swift Sources/AresNativeVoiceContext.swift "$OUT"/*.o \
    -framework Foundation -framework UIKit -framework CoreGraphics \
    -framework UniformTypeIdentifiers -framework SafariServices -framework AVFoundation -framework CoreMedia \
    -framework Photos -framework PhotosUI -framework ImageIO -framework SwiftUI -framework Translation \
    -Xlinker -install_name -Xlinker @rpath/AresVK.dylib \
    -o "$OUTPUT"
