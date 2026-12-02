#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ "$#" -ne 3 ]; then echo "usage: test-ui.sh simulator-udid dylib output-directory" >&2; exit 2; fi
DEVICE=$1
DYLIB=$2
RESULTS=$3
ROOT=$(pwd)
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
mkdir -p "$RESULTS"
RESULTS=$(cd "$RESULTS" && pwd)
PROJECT="$OUT/AresVKHost.xcodeproj"
python3 Tools/generate_ui_project.py "$ROOT" "$PROJECT" "$DYLIB"
xcodebuild -project "$PROJECT" -list
xcodebuild test -project "$PROJECT" -scheme AresVKHost -configuration Debug \
    -destination "platform=iOS Simulator,id=$DEVICE" -parallel-testing-enabled NO \
    -derivedDataPath "$OUT/DerivedData" -resultBundlePath "$RESULTS/AresVKHost.xcresult" \
    -maximum-concurrent-test-simulator-destinations 1
