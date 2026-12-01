#!/bin/sh
set -eu
cd "$(dirname "$0")"
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
xcrun --sdk macosx clang -fobjc-arc -Wall -Wextra -ISources -framework Foundation -framework CoreFoundation Sources/AresPreferences.m Sources/AresLinks.m Sources/AresCategories.m Tests/test_local.m -o "$OUT/test-local"
"$OUT/test-local"
