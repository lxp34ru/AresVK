#!/bin/sh
set -eu
cd "$(dirname "$0")"
MODE=${1:-both}
case "$MODE" in both|--regression-only|--ui-only) ;; *) echo "usage: test-simulator.sh [--regression-only|--ui-only]" >&2; exit 2;; esac
[ "$#" -le 1 ] || exit 2
mkdir -p build/ui-test-results
REPORTS="$(pwd)/build/ui-test-results"
if ! command -v xcrun >/dev/null 2>&1 || ! xcrun --find simctl >/dev/null 2>&1; then
    echo "SKIP: Xcode simctl is unavailable"; exit 77
fi
OUT=$(mktemp -d)
DEVICE=""
LAUNCH=""
cleanup(){
    if [ -n "$LAUNCH" ]; then kill "$LAUNCH" >/dev/null 2>&1 || true; fi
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
choices=[]
for r in runtimes:
    if ver(r.get("version","")) < (17,6): continue
    supported=r.get("supportedDeviceTypes") or []
    ids={x.get("identifier") for x in supported}
    devices=[x for x in d.get("devicetypes",[]) if x.get("name","").startswith("iPhone") and (not ids or x.get("identifier") in ids)]
    choices.extend((r,dev) for dev in devices)
if not choices: sys.exit(1)
# Device behavior matters for Files and scene transitions. Prefer the actual
# target model across all available runtimes, then a standard iPhone window.
def priority(pair):
    runtime, device = pair
    name = device["name"]
    return (name == "iPhone 14 Pro Max", name != "iPhone Duo", ver(runtime.get("version","")),
            "Pro Max" in name, ver(name))
r, device = max(choices, key=priority)
print(r["identifier"]); print(device["identifier"]); print(r.get("version","?")); print(device["name"])
PY
then
    echo "SKIP: no compatible installed iOS Simulator runtime/device"; exit 77
fi
RUNTIME=$(sed -n '1p' "$OUT/selection")
TYPE=$(sed -n '2p' "$OUT/selection")
echo "Simulator target: $(sed -n '4p' "$OUT/selection"), iOS $(sed -n '3p' "$OUT/selection")"
cp "$OUT/selection" "$REPORTS/simulator-${MODE#--}.txt"
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)
ARCH=$(uname -m)
APP="$OUT/AresVKFixture.app"
mkdir -p "$APP/Frameworks"
cp Tests/Simulator/Info.plist "$APP/Info.plist"
# Use the same library build as the device, with simulator platform target.
sh build-library.sh iphonesimulator "$ARCH-apple-ios17.6-simulator" "$APP/Frameworks/AresVK.dylib"
xcrun --sdk iphonesimulator clang -target "$ARCH-apple-ios17.6-simulator" -isysroot "$SDK" \
    -fobjc-arc -Wall -Wextra -Wno-unused-parameter -ISources \
    -framework Foundation -framework UIKit -framework CoreGraphics -framework ImageIO -framework Photos -framework QuartzCore \
    "$APP/Frameworks/AresVK.dylib" -Wl,-rpath,@executable_path/Frameworks \
    Tests/test_runtime_policy.m Tests/test_photo_policy.m Tests/test_audio_export.m Tests/test_video_policy.m Tests/test_media_lease.m \
    Tests/Simulator/Accountless.m Tests/Simulator/TestHost.m Tests/Simulator/PhotosFixture.m Tests/Simulator/FilesFixture.m Tests/Simulator/main.m -o "$APP/AresVKFixture"
xcrun otool -L "$APP/AresVKFixture"
codesign --force --sign - "$APP/Frameworks/AresVK.dylib"
codesign --force --sign - "$APP"
DEVICE=$(xcrun simctl create "AresVK disposable test" "$TYPE" "$RUNTIME")
xcrun simctl boot "$DEVICE"
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl install "$DEVICE" "$APP"
DATA=$(xcrun simctl get_app_container "$DEVICE" org.aresvk.fixture data)
RESULT="$DATA/Documents/ares-test-result.json"
if [ "$MODE" = "--ui-only" ]; then
    sh test-ui.sh "$DEVICE" "$APP/Frameworks/AresVK.dylib" "$REPORTS"
    exit 0
fi
run_fixture(){
    PHASE="$DATA/Documents/ares-test-phase.txt"
    CONSOLE="$REPORTS/console-$1.log"
    STDOUT="$REPORTS/stdout-$1.log"
    LAUNCH_LOG="$REPORTS/launch-$1.log"
    rm -f "$RESULT" "$PHASE"
    : > "$CONSOLE"
    : > "$STDOUT"
    # Keep launch acknowledgement separate from the app's output and lifetime.
    xcrun simctl launch --stdout="$STDOUT" --stderr="$CONSOLE" "$DEVICE" org.aresvk.fixture \
        "--ares-fixture-phase=$1" >"$LAUNCH_LOG" 2>&1 &
    LAUNCH=$!
    i=0
    launch_status=pending
    while [ "$i" -lt 120 ]; do
        if [ -n "$LAUNCH" ] && ! kill -0 "$LAUNCH" 2>/dev/null; then
            launch_status=0
            wait "$LAUNCH" || launch_status=$?
            LAUNCH=""
            if [ "$launch_status" != 0 ]; then break; fi
        fi
        if [ "$launch_status" = 0 ] && [ -f "$RESULT" ]; then break; fi
        sleep 1
        i=$((i+1))
    done
    if [ -f "$PHASE" ]; then cp "$PHASE" "$REPORTS/phase-$1.txt"; fi
    if [ "$launch_status" != 0 ] || [ ! -f "$RESULT" ]; then
        echo "FAIL: isolated test did not produce its result ($1, simctl launch: $launch_status)"
        if [ -n "$LAUNCH" ]; then
            kill "$LAUNCH" 2>/dev/null || true
            wait "$LAUNCH" || true
            LAUNCH=""
        fi
        cat "$LAUNCH_LOG" || true
        if [ -f "$PHASE" ]; then printf 'Last fixture phase: '; cat "$PHASE"; echo; fi
        cat "$CONSOLE" || true
        xcrun simctl io "$DEVICE" screenshot "$REPORTS/simulator-$1.png" || true
        xcrun simctl spawn "$DEVICE" log show --last 3m \
            --predicate 'process == "AresVKFixture" OR eventMessage CONTAINS "org.aresvk.fixture"' \
            --style compact >"$REPORTS/unified-$1.log" 2>&1 || true
        tail -n 160 "$REPORTS/unified-$1.log" || true
        exit 1
    fi
    cp "$RESULT" "$OUT/result-$1.json"
    cp "$RESULT" "$REPORTS/result-$1.json"
    xcrun simctl terminate "$DEVICE" org.aresvk.fixture
    cat "$LAUNCH_LOG"
    cat "$CONSOLE"
}
xcrun simctl privacy "$DEVICE" grant photos-add org.aresvk.fixture
run_fixture first
xcrun simctl privacy "$DEVICE" revoke photos-add org.aresvk.fixture
run_fixture relaunch
python3 - "$OUT/result-first.json" "$OUT/result-relaunch.json" <<'PY'
import json,sys,uuid
reports=[json.load(open(p)) for p in sys.argv[1:]]
for r in reports:
    assert r["result"]=="PASS" and len(r["tests"])==11
    uuid.UUID(r["launch_id"])
    host=r["test_host"]
    assert host["scope"]=="synthetic UIKit screens; shared production policies; NOT native Hvosty adapters"
    assert host["screens"]==["feed","messages","stories","profiles","music","video"]
    assert host["navigation_cycles"]==20 and host["allowed_actions"]==4 and host["denied_actions"]==4
    assert host["source_preserved"] is True and host["settings_roundtrip"] is True and host["host_guard_intact"] is True
assert reports[0]["launch_id"]!=reports[1]["launch_id"]
expected_cases={"public UIKit tab projection and selection","invalid layout leaves fixture unchanged",
                "cross-process local layout persistence","synthetic HTTP and retry policy",
                "generated PNG validation and batch limits","generated WAV staging and cleanup",
                "generated H264 video validation and staging","UIKit paired visibility lease reuse and reparenting","UIKit single visibility lease and owner lifetime","UIKit bar item visibility and changed action","UIKit menu reuse and current-label guard","shared media reservation and stale release"}
for r,phase,state in zip(reports,("first","relaunch"),("saved","restored_and_reset")):
    assert r["scope"]=="isolated iOS simulator fixture; NOT Hvosty"
    photos=r["photos_fixture"]
    assert photos["source_preserved"] is True
    assert photos["authorization"]==("granted" if phase=="first" else "denied")
    assert photos["requested"]==photos["saved"]==(3 if phase=="first" else 0)
    assert photos["photos"]==(2 if phase=="first" else 0) and photos["videos"]==(1 if phase=="first" else 0)
    assert photos["shared_writer"] is True and photos["rejected_invalid"]==4
    files=r["files_fixture"]
    assert files=={"presented":True,"programmatically_dismissed":True,"user_save_tested":False,
                   "source_preserved":True,"cleanup":True,"discarded_rejected":True}
    a=r["accountless"]
    assert a["phase"]==phase and a["layout_state"]==state
    assert a["account_used"] is False and a["vk_network_used"] is False
    assert len(a["cases"])==len(expected_cases) and set(a["cases"])==expected_cases
assert reports[0]["accountless"]["previous_launch_id"] is None
assert reports[1]["accountless"]["previous_launch_id"]==reports[0]["launch_id"]
print(json.dumps({"result":"PASS","scope":"isolated dylib fixture; two fresh process launches with verified persistence","runs":reports},ensure_ascii=False,indent=2))
PY

# Keep the original one-command mode for local developers. CI uses two
# independent disposable devices, so a failed media probe cannot mask UI tests.
if [ "$MODE" = "both" ]; then
    sh test-ui.sh "$DEVICE" "$APP/Frameworks/AresVK.dylib" "$REPORTS"
fi
