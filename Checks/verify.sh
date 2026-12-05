#!/bin/sh
# Verifies skill packaging/install, Swift core tests, Xcode Simulator build,
# built-product plist/widget/localization outputs, and optional Simulator UI tests.
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
dest=${1:-}
if [ "$#" -gt 1 ]; then echo "Usage: $0 [simulator-UDID]" >&2; exit 2; fi

run=$(mktemp -d "/tmp/ios-quality-verify.XXXXXX")
mkdir -p "$run/cache/clang" "$run/cache/swift" "$run/tmp"
export TMPDIR="$run/tmp"
export CLANG_MODULE_CACHE_PATH="$run/cache/clang"
export SWIFT_MODULECACHE_PATH="$run/cache/swift"

echo "Artifacts: $run"
xcodebuild -version

# 1. Agent Skill bundle validation, standalone install smoke test, and ZIP package check.
./Checks/install-skill.sh --check-only
./Checks/install-skill.sh --target dir "$run/skill-smoke" > "$run/skill-install.log"
./Checks/install-skill.sh --zip "$run/ios-quality.zip" > "$run/skill-zip.log"
echo "Skill smoke install & zip: OK"

# 1b. Eval case structure, evals.json sync, trigger routing check, and legacy-API scan of the lab (advisory).
for case in evals/*/; do
    for f in prompt.md case.yaml; do [ -f "$case$f" ] || { echo "Missing $case$f" >&2; exit 1; }; done
    ls "$case"graders/*.md > /dev/null 2>&1 || { echo "No graders in $case" >&2; exit 1; }
done
echo "Eval cases: $(ls -d evals/*/ | wc -l | tr -d ' ') OK"
python3 -I Checks/export-evals.py --check
python3 -I Checks/trigger-check.py > "$run/trigger-check.log" || { cat "$run/trigger-check.log"; exit 1; }
tail -1 "$run/trigger-check.log"
skills/ios-quality/scripts/legacy-api-scan.sh --summary lab | tail -1

# 2. Deterministic Swift package core tests.
(cd lab && swift test --disable-sandbox --scratch-path "$run/swift") > "$run/swift.log" 2>&1 || { cat "$run/swift.log"; exit 1; }
grep 'Executed .*tests' "$run/swift.log" | tail -1

# 3. Xcode Simulator build (or full UI test suite when an explicit simulator UDID is passed).
if [ -z "$dest" ]; then
    action=build
    destination='generic/platform=iOS Simulator'
else
    case "$dest" in *[!A-Fa-f0-9-]*) echo "Expected a simulator UDID" >&2; exit 2;; esac
    action=test
    destination="platform=iOS Simulator,id=$dest"
fi

xcodebuild -project lab/LumoLab.xcodeproj -scheme LumoLab -destination "$destination" \
    -derivedDataPath "$run/xcode" -resultBundlePath "$run/result.xcresult" \
    -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO "$action" > "$run/xcode.log" 2>&1 ||
    { tail -80 "$run/xcode.log"; exit 1; }
grep -E '\*\* (BUILD|TEST) SUCCEEDED' "$run/xcode.log"

# 4. Inspect built product for embedded WidgetKit extension, URL scheme, and compiled localizations.
app="$run/xcode/Build/Products/Debug-iphonesimulator/LumoLab.app"
widget_plist="$app/PlugIns/LabWidget.appex/Info.plist"
[ -d "$app" ] || { echo "Missing built app at $app" >&2; exit 1; }
[ -f "$widget_plist" ] || { echo "Missing embedded widget plist at $widget_plist" >&2; exit 1; }

plutil -lint "$app/Info.plist" > /dev/null
plutil -lint "$widget_plist" > /dev/null

ext_point=$(plutil -extract NSExtension.NSExtensionPointIdentifier raw -expect string "$widget_plist")
[ "$ext_point" = "com.apple.widgetkit-extension" ] || { echo "Unexpected extension point: $ext_point" >&2; exit 1; }

url_scheme=$(plutil -extract CFBundleURLTypes.0.CFBundleURLSchemes.0 raw -expect string "$app/Info.plist")
[ "$url_scheme" = "lumolab" ] || { echo "Unexpected URL scheme: $url_scheme" >&2; exit 1; }

[ -f "$app/en.lproj/Localizable.strings" ] || { echo "Missing compiled en.lproj/Localizable.strings" >&2; exit 1; }
[ -f "$app/ar.lproj/Localizable.strings" ] || { echo "Missing compiled ar.lproj/Localizable.strings" >&2; exit 1; }
echo "Built product checks: embedded LabWidget.appex ($ext_point), scheme=$url_scheme, en+ar strings OK"
