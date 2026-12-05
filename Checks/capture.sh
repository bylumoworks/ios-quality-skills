#!/bin/sh
# Captures Broken/Repaired screenshots of the adaptive, localization and navigation recipes in light/dark and at
# default/AX XXXL text size on one simulator, exports them as PNGs and writes manifest.json beside them.
# Usage: ./Checks/capture.sh <simulator-UDID> [output-dir]
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then echo "Usage: $0 <simulator-UDID> [output-dir]" >&2; exit 2; fi
udid=$1
case "$udid" in *[!A-Fa-f0-9-]*|"") echo "Expected a simulator UDID" >&2; exit 2;; esac
out=${2:-"$(dirname "$root")/ios-quality-skills-artifacts/visual"}
mkdir -p "$out"
out=$(CDPATH= cd -- "$out" && pwd)

run=$(mktemp -d "/tmp/ios-quality-capture.XXXXXX")
mkdir -p "$run/cache/clang" "$run/cache/swift" "$run/tmp"
export TMPDIR="$run/tmp" CLANG_MODULE_CACHE_PATH="$run/cache/clang" SWIFT_MODULECACHE_PATH="$run/cache/swift"
echo "Output: $out (work dir $run)"

# Boot only the requested simulator; never touch any other device.
state=$(xcrun simctl list devices -j | python3 -I -c 'import json,sys
u=sys.argv[1]
print(next((d["state"] for r in json.load(sys.stdin)["devices"].values() for d in r if d["udid"]==u), "missing"))' "$udid")
[ "$state" = missing ] && { echo "No simulator with UDID $udid" >&2; exit 2; }
[ "$state" = Booted ] || xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b > /dev/null

# Deterministic baseline: default system text size (the test overrides it per launch) and a fixed status bar.
xcrun simctl ui "$udid" content_size large
cleanup() { xcrun simctl status_bar "$udid" clear || true; xcrun simctl ui "$udid" appearance light || true; }
trap cleanup EXIT INT TERM
xcrun simctl status_bar "$udid" override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
    --cellularMode active --cellularBars 4 --operatorName '' --batteryState charged --batteryLevel 100

rm -rf "$out"/VisualCapture-*.xcresult "$out/manifest.json"
rm -f "$out"/*.png
xcode() { xcodebuild -project lab/LumoLab.xcodeproj -scheme LumoLab -destination "platform=iOS Simulator,id=$udid" \
    -derivedDataPath "$run/xcode" -only-testing:LumoLabUITests/VisualCaptureTests \
    -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO "$@"; }
xcode build-for-testing > "$run/build.log" 2>&1 || { tail -80 "$run/build.log"; exit 1; }

# The -UIUserInterfaceStyle launch argument is ignored on iOS 27.2, so appearance is a real system setting per run.
# Text size is a launch argument the test passes per app launch (-UIPreferredContentSizeCategoryName).
for appearance in light dark; do
    xcrun simctl ui "$udid" appearance "$appearance"
    TEST_RUNNER_LUMO_CAPTURE_APPEARANCE=$appearance xcode -resultBundlePath "$out/VisualCapture-$appearance.xcresult" \
        test-without-building > "$run/test-$appearance.log" 2>&1 || { tail -80 "$run/test-$appearance.log"; exit 1; }
    echo "$appearance: $(grep -E 'Executed .* tests' "$run/test-$appearance.log" | tail -1 | sed 's/^[[:space:]]*//')"
    grep -q '\*\* TEST EXECUTE SUCCEEDED \*\*' "$run/test-$appearance.log" || { echo "Test run did not succeed" >&2; exit 1; }
    mkdir -p "$run/export-$appearance"
    xcrun xcresulttool export attachments --path "$out/VisualCapture-$appearance.xcresult" \
        --output-path "$run/export-$appearance" --filter '*.png' > /dev/null
done

xcrun simctl list devices runtimes -j > "$run/devices.json"
xcodebuild -version > "$run/xcode-version.txt"
python3 -I Checks/capture-manifest.py "$out" "$udid" "$run/devices.json" "$run/xcode-version.txt" \
    lab/App/LumoLabApp.swift "$run/export-light" "$run/export-dark"
