#!/bin/sh
set -eu
cd "$(dirname "$0")"
if ! command -v xcrun >/dev/null 2>&1 || ! xcrun --find simctl >/dev/null 2>&1; then
    echo "SKIP: Xcode simctl is unavailable"; exit 77
fi
OUT=$(mktemp -d)
DEVICE=""
cleanup(){
    if [ -n "$DEVICE" ]; then
        xcrun simctl shutdown "$DEVICE" >/dev/null 2>&1 || true
        xcrun simctl delete "$DEVICE" >/dev/null 2>&1 || true
    fi
    rm -rf "$OUT"
}
trap cleanup EXIT
xcrun simctl list -j > "$OUT/devices.json"
# Choose an available iOS runtime and compatible iPhone, preferring the user's model.
if ! python3 - "$OUT/devices.json" > "$OUT/selection" <<'PY'
import json,re,sys
d=json.load(open(sys.argv[1]))
runtimes=[r for r in d.get("runtimes",[]) if r.get("isAvailable") and r.get("identifier","").startswith("com.apple.CoreSimulator.SimRuntime.iOS-")]
def ver(v):
    return tuple(int(x) for x in re.findall(r"\d+",v)[:3])
runtimes.sort(key=lambda r:ver(r.get("version","")),reverse=True)
for r in runtimes:
    if ver(r.get("version","")) < (17,6): continue
    supported=r.get("supportedDeviceTypes") or []
    ids={x.get("identifier") for x in supported}
    devices=[x for x in d.get("devicetypes",[]) if x.get("name","").startswith("iPhone") and (not ids or x.get("identifier") in ids)]
    devices.sort(key=lambda x:(x.get("name")=="iPhone 14 Pro Max", "Pro Max" in x.get("name",""), ver(x.get("name",""))),reverse=True)
    if devices:
        print(r["identifier"]); print(devices[0]["identifier"]); print(r.get("version","?")); print(devices[0]["name"])
        sys.exit(0)
sys.exit(1)
PY
then
    echo "SKIP: no compatible installed iOS Simulator runtime/device"; exit 77
fi
RUNTIME=$(sed -n '1p' "$OUT/selection")
TYPE=$(sed -n '2p' "$OUT/selection")
echo "Simulator target: $(sed -n '4p' "$OUT/selection"), iOS $(sed -n '3p' "$OUT/selection")"
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
ARCH=$(uname -m)
APP="$OUT/AresVKFixture.app"
mkdir -p "$APP/Frameworks"
cp Tests/Simulator/Info.plist "$APP/Info.plist"
# Build every production translation unit, without modifying the exact host guard.
# Sources are controlled repository paths with no spaces.
SOURCES=$(find Sources -maxdepth 1 \( -name '*.m' -o -name '*.c' \) -type f | LC_ALL=C sort)
xcrun --sdk iphonesimulator clang -target "$ARCH-apple-ios17.6-simulator" -isysroot "$SDK" \
    -dynamiclib -install_name @rpath/AresVK.dylib \
    -fobjc-arc -Wall -Wextra -Wno-unused-parameter -ISources \
    -framework Foundation -framework UIKit -framework CoreGraphics -framework UniformTypeIdentifiers \
    -framework SafariServices -framework AVFoundation -framework Photos \
    $SOURCES -o "$APP/Frameworks/AresVK.dylib"
xcrun --sdk iphonesimulator clang -target "$ARCH-apple-ios17.6-simulator" -isysroot "$SDK" \
    -fobjc-arc -Wall -Wextra -Wno-unused-parameter -ISources \
    -framework Foundation -framework UIKit -framework CoreGraphics \
    "$APP/Frameworks/AresVK.dylib" -Wl,-rpath,@executable_path/Frameworks \
    Tests/test_runtime_policy.m Tests/Simulator/main.m -o "$APP/AresVKFixture"
xcrun otool -L "$APP/AresVKFixture"
codesign --force --sign - "$APP/Frameworks/AresVK.dylib"
codesign --force --sign - "$APP"
DEVICE=$(xcrun simctl create "AresVK disposable test" "$TYPE" "$RUNTIME")
xcrun simctl boot "$DEVICE"
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl install "$DEVICE" "$APP"
DATA=$(xcrun simctl get_app_container "$DEVICE" org.aresvk.fixture data)
RESULT="$DATA/Documents/ares-test-result.json"
run_fixture(){
    rm -f "$RESULT"
    xcrun simctl launch "$DEVICE" org.aresvk.fixture
    i=0
    while [ ! -f "$RESULT" ] && [ "$i" -lt 60 ]; do
        sleep 1
        i=$((i+1))
    done
    if [ ! -f "$RESULT" ]; then
        echo "FAIL: isolated test did not produce its result"
        xcrun simctl spawn "$DEVICE" log show --last 2m --predicate 'process == "AresVKFixture"' --style compact || true
        exit 1
    fi
    cp "$RESULT" "$OUT/result-$1.json"
    xcrun simctl terminate "$DEVICE" org.aresvk.fixture
}
run_fixture first
run_fixture relaunch
python3 - "$OUT/result-first.json" "$OUT/result-relaunch.json" <<'PY'
import json,sys,uuid
reports=[json.load(open(p)) for p in sys.argv[1:]]
for r in reports:
    assert r["result"]=="PASS" and len(r["tests"])==8
    uuid.UUID(r["launch_id"])
assert reports[0]["launch_id"]!=reports[1]["launch_id"]
print(json.dumps({"result":"PASS","scope":"isolated dylib fixture; two fresh process launches","runs":reports},ensure_ascii=False,indent=2))
PY
