#!/bin/sh
set -eu
cd "$(dirname "$0")"
if [ "$#" -ne 3 ]; then echo "usage: test-ui.sh simulator-udid dylib output-directory" >&2; exit 2; fi
DEVICE=$1
DYLIB=$2
RESULTS=$3
ROOT=$(pwd)
OUT=$(mktemp -d)
LOGGER=""
cleanup(){
    if [ -n "$LOGGER" ]; then kill "$LOGGER" 2>/dev/null || true; fi
    rm -rf "$OUT"
}
trap cleanup EXIT
mkdir -p "$RESULTS"
RESULTS=$(cd "$RESULTS" && pwd)
PROJECT="$OUT/AresVKHost.xcodeproj"
ARCH=$(uname -m)
case "$ARCH" in arm64|x86_64) ;; *) echo "Unsupported native simulator architecture: $ARCH" >&2; exit 2;; esac
xcrun lipo -verify_arch "$ARCH" "$DYLIB"
echo "XCUITest native simulator architecture: $ARCH"
python3 Tools/generate_ui_project.py "$ROOT" "$PROJECT" "$DYLIB"
# Clear only this disposable app's prior benchmark report. Preserve the logs
# and any newly produced measurements even if XCTest fails.
DATA=$(xcrun simctl get_app_container "$DEVICE" org.aresvk.fixture data)
rm -f "$DATA/Documents/ares-navigation-metrics.json"
# Give the installed fixture add-only access on this disposable simulator.
# The isolated regressions use separate launches to verify denial and cancellation.
xcrun simctl privacy "$DEVICE" grant photos-add org.aresvk.fixture
PIPE="$OUT/xcodebuild.pipe"
mkfifo "$PIPE"
# Stream and retain the same log, including a partial run stopped by CI.
tee "$RESULTS/xcodebuild.log" <"$PIPE" &
LOGGER=$!
rc=0
xcodebuild test -project "$PROJECT" -scheme AresVKHost -configuration Debug \
    -destination "platform=iOS Simulator,id=$DEVICE" -parallel-testing-enabled NO \
    -derivedDataPath "$OUT/DerivedData" -resultBundlePath "$RESULTS/AresVKHost.xcresult" \
    -maximum-concurrent-test-simulator-destinations 1 \
    ARCHS="$ARCH" ONLY_ACTIVE_ARCH=YES >"$PIPE" 2>&1 || rc=$?
wait "$LOGGER"
LOGGER=""
# Capture only the test host's diagnostic messages. Do not query other apps
# or enumerate files outside its dedicated output directory.
xcrun simctl spawn "$DEVICE" log show --last 20m --predicate 'process == "AresVKFixture" AND eventMessage CONTAINS "ARES_FILES_"' --style compact >"$RESULTS/files-diagnostics.log" 2>&1 || true
cat "$RESULTS/files-diagnostics.log" || true
# Xcode may reinstall the target; resolve its current data container again.
DATA=$(xcrun simctl get_app_container "$DEVICE" org.aresvk.fixture data || true)
if [ -n "$DATA" ] && [ -f "$DATA/Documents/ares-navigation-metrics.json" ]; then
    cp "$DATA/Documents/ares-navigation-metrics.json" "$RESULTS/navigation-metrics.json"
fi
if [ -n "$DATA" ]; then
    python3 - "$DATA/Documents/AresVK Export Tests" >"$RESULTS/files-output-inventory.json" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
items = []
if root.is_dir() and not root.is_symlink():
    for item in sorted(root.iterdir(), key=lambda p:p.name):
        if item.is_file() and not item.is_symlink():
            items.append({"name":item.name,"bytes":item.stat().st_size})
print(json.dumps(items, ensure_ascii=False, indent=2))
PY
fi
if [ "$rc" -ne 0 ]; then exit "$rc"; fi
# Passing UI tests without the benchmark artifact is an incomplete run.
python3 - "$RESULTS/navigation-metrics.json" <<'PY'
import json, math, sys
with open(sys.argv[1]) as f:
    report = json.load(f)
assert report["scope"] == "synthetic UIKit host; not device performance"
assert report["cycles"] == 60
assert isinstance(report["elapsed_ms"], (int, float)) and math.isfinite(report["elapsed_ms"]) and report["elapsed_ms"] > 0
for key in ("footprint_before", "footprint_after", "footprint_after_settling"):
    assert type(report[key]) is int and report[key] > 0
assert isinstance(report["settling_ms"], (int, float)) and math.isfinite(report["settling_ms"]) and report["settling_ms"] >= 200
for key in ("immediate_release_cycles", "settled_release_cycles", "settled_views", "settled_bar_items"):
    assert type(report[key]) is int and 0 <= report[key] <= 60
assert report["immediate_release_cycles"] <= report["settled_release_cycles"] <= min(report["settled_views"], report["settled_bar_items"])
assert report["os_version"] and report["model"]
print("PASS: actual synthetic navigation metrics recorded")
print(json.dumps(report, indent=2))
PY
