# Debugging Toolbox

Purpose: quick, copy-pasteable recipes for putting an iOS app into specific states and inspecting it: launch arguments, environment variables, Info.plist keys, `simctl`, memory tools, `plutil`, schemes, and development assets. Items marked "verify" are remembered but not confirmed against the current SDK.

Assumes Xcode 27 command-line tools (`xcode-select -p` points at Xcode); checked against Xcode 27.2 / iOS 27.2 SDK (Dec 2026). Replace `com.example.MyApp` with the real bundle ID.

Apple docs: [Xcode](https://developer.apple.com/documentation/xcode) · [Information property list](https://developer.apple.com/documentation/bundleresources/information-property-list) · [TN3192: UIRequiresFullScreen](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key) · [Xcode 27.2 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes)

## Contents
1. Launch arguments · 2. Environment variables · 3. Useful Info.plist keys · 4. simctl recipes · 5. Memory: vmmap, leaks, heap, footprint, memgraphs · 6. plutil (and PlistBuddy) · 7. Scheme configuration tips · 8. Development assets and preview content

Open only the section you need (search for its heading).

## 1. Launch arguments

Set in Edit Scheme > Run > Arguments > "Arguments Passed On Launch" (one per line, leading dash) or via `xcrun simctl launch booted com.example.MyApp -Key value`.

How they work: `-Key value` pairs land in the `NSArgumentDomain` of `UserDefaults`, overriding stored values for that process only. Read your own with `UserDefaults.standard.bool(forKey: "Key")`. Also visible raw in `ProcessInfo.processInfo.arguments` (useful for flags without values, e.g. `--uitesting`).

Localization and layout:

| Argument | Effect |
|---|---|
| `-AppleLanguages "(es)"` | Run in Spanish without changing the device language |
| `-AppleLocale es_MX` | Region/formatting locale |
| `-NSDoubleLocalizedStrings YES` | Doubles every localized string to expose truncation (note plural "Strings"; the book misspells it) |
| `-NSShowNonLocalizedStrings YES` | Logs/highlights strings missing from the localization table (shown in uppercase) |
| `-NSForceRightToLeftWritingDirection YES` | Pseudo-RTL layout without an RTL language |
| `-AppleTextDirection YES` | Use with the above for RTL text direction (verify still needed) |
| `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXL` | Force a Dynamic Type size for one launch (works in iOS 27.2 UI tests via `launchArguments`; `simctl ui content_size` changes it system-wide). There is no working launch argument for dark mode on iOS 27.2 (`-UIUserInterfaceStyle` is ignored): use `xcrun simctl ui <udid> appearance dark` between runs |

Prefer Scheme > Run > Options > App Language / App Region (including "Double-Length Pseudolanguage", "Right-to-Left Pseudolanguage", "Accented Pseudolanguage") over hand-written args where possible.

UIKit/SwiftUI diagnostics:

| Argument | Effect |
|---|---|
| `-UIViewLayoutFeedbackLoopDebuggingThreshold 100` | Traps Auto Layout feedback loops after N passes and logs the views involved |
| `-_UIConstraintBasedLayoutLogUnsatisfiable YES` | Unsatisfiable constraint logging (default on; set NO to silence) |
| `-UIFocusLoopDebuggerEnabled YES` | Focus loop debugging overlay/logging for focus-based navigation (iPad keyboard, tvOS) |
| `-UITraitCollectionChangeLoggingEnabled YES` | Logs trait collection changes (useful with `registerForTraitChanges`) |

Core Data / CloudKit:

| Argument | Effect |
|---|---|
| `-com.apple.CoreData.SQLDebug 1` (to `4`) | Logs generated SQL; higher = more detail |
| `-com.apple.CoreData.ConcurrencyDebug 1` | Traps cross-queue managed object access. Use in every debug scheme |
| `-com.apple.CoreData.MigrationDebug 1` | Logs migration steps |
| `-com.apple.CoreData.CloudKitDebug 1` (to `3`) | NSPersistentCloudKitContainer / SwiftData CloudKit sync logs |
| `-com.apple.CoreData.Logging.stderr 1` | Sends Core Data logs to stderr (verify) |

App-defined arguments (your own): `-UITestResetData YES`, `-DemoMode YES`, `-SkipOnboarding YES`. Read via `UserDefaults` and gate the code path with `#if DEBUG` so it cannot ship.

## 2. Environment variables

Set in Edit Scheme > Run > Arguments > "Environment Variables" or with `SIMCTL_CHILD_` prefix for `simctl launch`. Read via `ProcessInfo.processInfo.environment["KEY"]`. They live in the scheme, so an archived/App Store build launched from the Home Screen never sees them; still wrap usage in `#if DEBUG`.

| Variable | Value | Effect |
|---|---|---|
| `NSZombieEnabled` | `YES` | Keeps deallocated Obj-C objects as zombies to catch messages to freed objects (also Scheme > Diagnostics > Zombie Objects) |
| `MallocStackLogging` | `1` | Records allocation stacks for `leaks`/`malloc_history`/memory graph backtraces (or Diagnostics > Malloc Stack Logging) |
| `MallocScribble` | `1` | Fills freed memory with 0x55 to surface use-after-free |
| `LIBDISPATCH_COOPERATIVE_POOL_STRICT` | `1` | Shrinks the Swift concurrency cooperative pool to one thread per QoS so blocking calls inside tasks deadlock visibly |
| `OS_ACTIVITY_MODE` | `disable` | Hides system os_log noise in the Xcode console, but also hides your own `Logger` output; prefer console filtering in Xcode 15+ |
| `_XCAppClipURL` | URL | Invocation URL passed to an App Clip when run from Xcode |
| `CI_PRINT_TREE` | e.g. `1` or `"7 pdf"` | Prints/dumps Core Image filter graphs (verify value syntax) |
| `CFNETWORK_DIAGNOSTICS` | `1`-`3` | Verbose CFNetwork logging (verify still honored) |
| `SQLITE_ENABLE_THREAD_ASSERTIONS` | `1` | SQLite threading assertions (verify) |
| `_XCWidgetKind` / `_XCWidgetFamily` / `_XCWidgetDefaultView` | | Set by Xcode in widget extension schemes to choose which widget/family/view to launch |

Not useful anymore: `DYLD_PRINT_STATISTICS` (no output with dyld4; use the App Launch Instruments template instead).

App-defined pattern:

```swift
#if DEBUG
enum DebugEnv {
    static var forcePro: Bool { ProcessInfo.processInfo.environment["FORCE_PRO"] == "1" }
    static var useMockData: Bool { ProcessInfo.processInfo.environment["MOCK_DATA"] == "1" }
}
#endif
```

`ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"` detects SwiftUI previews.

## 3. Useful Info.plist keys

With `GENERATE_INFOPLIST_FILE = YES` many keys are build settings named `INFOPLIST_KEY_<Key>`; others go in the Info tab or a real Info.plist file.

| Key | Why |
|---|---|
| `ITSAppUsesNonExemptEncryption` = NO | Skip the export-compliance question on every upload (only if true: HTTPS/standard crypto exemptions apply) |
| `CFBundleDisplayName` | Home Screen name (localize via `InfoPlist.xcstrings`) |
| `CFBundleShortVersionString` / `CFBundleVersion` | Marketing version / build number; use `$(MARKETING_VERSION)` / `$(CURRENT_PROJECT_VERSION)` |
| `UIApplicationSceneManifest` > `UIApplicationSupportsMultipleScenes` | Multi-window on iPad. The scene manifest (scene lifecycle) is mandatory with the iOS 27 SDK; a non-scene app fails to launch |
| `UILaunchScreen` (or `UILaunchScreens` / `UILaunchStoryboardName` / `UILaunchStoryboards`) | Launch screen; one of these is required for App Store builds made with the iOS 27 SDK |
| `NSUserActivityTypes` | Activity types the app handles (Handoff, windows, intents) |
| `CFBundleURLTypes` | Custom URL schemes |
| `LSApplicationQueriesSchemes` | Schemes you may test with `canOpenURL` (max 50). `canOpenURL` is deprecated in iOS 27: open the URL and handle failure instead |
| `UIApplicationShortcutItems` | Static Home Screen quick actions |
| `CoreSpotlightContinuation` = YES | Continue a Spotlight search inside the app |
| `INAlternativeAppNames` | Extra names Siri accepts for the app |
| `UIBackgroundModes` | audio, location, fetch, remote-notification, processing, voip |
| `BGTaskSchedulerPermittedIdentifiers` | Required list for `BGTaskScheduler` task IDs |
| `NSSupportsLiveActivities` = YES | Live Activities |
| `LSSupportsOpeningDocumentsInPlace` + `UIFileSharingEnabled` | Expose Documents folder in Files app and open in place |
| `UISupportsDocumentBrowser` | Document-based app browser |
| `UIViewControllerBasedStatusBarAppearance` | Whether VCs control status bar style |
| `UIWhitePointAdaptivityStyle` | How True Tone affects the app (e.g. photo apps: `UIWhitePointAdaptivityStyleReading` / `...Photo`) |
| `NSAppTransportSecurity` | ATS exceptions (keep narrow) |
| `NS*UsageDescription` | Purpose strings for every protected resource |
| `UIDesignRequiresCompatibility` = YES | iOS 26 only: temporary Liquid Glass opt-out. Ignored when building with the iOS 27 SDK; remove it |
| `UIRequiresFullScreen` | Deprecated (TN3192). Building against the iOS 27 SDK makes this key ineffective as a resize opt-out on iPhone and iPad: the window still changes size, in discrete steps that match device sizes. Plan layouts for every size instead of relying on it |
| `UIRequiresFullScreenIgnoredStartingWithVersion` | Per TN3192, sets the version from which the system ignores `UIRequiresFullScreen` |
| `NSExtension` > `NSExtensionActivationRule`, `NSExtensionPrincipalClass` | Share/action extension config |

Per-device variants: suffix keys with `~ipad` / `~iphone` (e.g. `UISupportedInterfaceOrientations~ipad`). With the iOS 27 SDK supported orientations are only a preference where the app is resizable (iPhone Mirroring, iPhone apps on iPad); the app-delegate orientation callback is deprecated in favor of `UIWindowSceneDelegate.supportedInterfaceOrientations(for:)`. Different Info.plist per configuration: set `INFOPLIST_FILE` per build configuration.

## 4. simctl recipes

`booted` targets a booted simulator (if several are booted it picks one; pass a UDID instead). List devices: `xcrun simctl list devices available`.

Never `erase`, reset privacy, wipe the keychain or uninstall apps on the simulator someone uses day to day: it may hold their own test accounts and data. For anything destructive or scripted, create a dedicated device (`xcrun simctl create "QA iPhone" "iPhone 17 Pro"` prints its UDID) and pass that UDID explicitly instead of `booted`; delete it when done (`xcrun simctl delete <udid>`).

```sh
# Boot / open / shutdown
xcrun simctl boot "iPhone 17 Pro"            # name or UDID (see `xcrun simctl list devices`)
open -a Simulator
xcrun simctl bootstatus booted               # wait until fully booted (add -b to boot if needed)
xcrun simctl shutdown all
xcrun simctl reboot booted                   # shut down and boot again (new in Xcode 27)
xcrun simctl erase <udid>                    # factory reset (device must be shut down)

# Install / launch / terminate
xcrun simctl install booted path/to/MyApp.app
xcrun simctl launch --console-pty booted com.example.MyApp -AppleLanguages "(de)"
SIMCTL_CHILD_MOCK_DATA=1 xcrun simctl launch booted com.example.MyApp   # env var for the app
xcrun simctl launch -w booted com.example.MyApp   # wait for debugger to attach
xcrun simctl terminate booted com.example.MyApp
xcrun simctl uninstall booted com.example.MyApp
xcrun simctl get_app_container booted com.example.MyApp data      # sandbox path (also: app, groups)
xcrun simctl listapps booted

# Deep links and pushes
xcrun simctl openurl booted "myapp://items/42"
xcrun simctl openurl booted "https://example.com/items/42"
xcrun simctl push booted com.example.MyApp payload.json          # <= 4096 bytes, needs "aps"
xcrun simctl push booted payload.apns                             # payload has "Simulator Target Bundle"

# Permissions (services: all, calendar, contacts-limited, contacts, location, location-always,
# photos-add, photos, media-library, microphone, motion, reminders, siri)
xcrun simctl privacy booted grant photos com.example.MyApp
xcrun simctl privacy booted revoke location com.example.MyApp
xcrun simctl privacy booted reset all com.example.MyApp
# Notifications and camera are NOT covered: uninstall the app to re-trigger those prompts.

# Clean status bar for screenshots
xcrun simctl status_bar booted override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularMode active --cellularBars 4 --wifiBars 3 --dataNetwork wifi --operatorName ""
xcrun simctl status_bar booted clear

# Appearance and accessibility
xcrun simctl ui booted appearance dark
xcrun simctl ui booted content_size accessibility-extra-extra-extra-large   # or increment / decrement
xcrun simctl ui booted increase_contrast enabled
# `simctl ui` options in Xcode 27.2: appearance, increase_contrast, content_size (run with no value to read).
# Other settings (Reduce Motion, Bold Text, VoiceOver) still need the Settings app or Xcode's Environment Overrides.

# Location
xcrun simctl location booted set 37.3349,-122.0090
xcrun simctl location booted start --speed=15 --interval=1 37.33,-122.03 37.35,-122.00
xcrun simctl location booted list            # built-in scenarios, then: run "<scenario>"
xcrun simctl location booted clear

# Media, pasteboard, keychain
xcrun simctl addmedia booted photo.heic clip.mov contact.vcf
echo "hello" | xcrun simctl pbcopy booted
xcrun simctl pbpaste booted
xcrun simctl keychain booted add-root-cert proxy-ca.pem       # trust a debugging proxy CA
xcrun simctl keychain booted reset

# Capture
xcrun simctl io booted screenshot shot.png
xcrun simctl io booted recordVideo --codec=h264 demo.mov      # Ctrl+C to stop

# Logs and misc
xcrun simctl spawn booted log stream --level debug --predicate 'subsystem == "com.example.MyApp"'
xcrun simctl getenv booted HOME
xcrun simctl icloud_sync booted
xcrun simctl diagnose                         # big archive; contains personal data, don't share blindly
```

Physical devices use `devicectl` instead (Xcode 15+): `xcrun devicectl list devices`, `xcrun devicectl device install app --device <id> MyApp.app`, `xcrun devicectl device process launch --device <id> com.example.MyApp`.

## 5. Memory: vmmap, leaks, heap, footprint, memgraphs

Simulator apps are host processes, so these run directly against them. For devices, export a memory graph from Xcode (Debug Memory Graph button, then File > Export Memory Graph) and run the tools on the `.memgraph` file.

```sh
pgrep -x MyApp                                # find the simulator app's pid
vmmap --summary MyApp                         # Physical footprint + per-region dirty/swapped
vmmap --summary MyApp.memgraph
vmmap -sortBySize MyApp | head -50
footprint MyApp                               # footprint breakdown by category
leaks MyApp                                   # needs MallocStackLogging for backtraces
leaks --outputGraph=/tmp/before.memgraph MyApp
leaks --diffFrom=/tmp/before.memgraph MyApp   # only leaks new since snapshot
heap -s -H MyApp                              # object counts sorted by size, human-readable
heap --diffFrom=/tmp/before.memgraph MyApp
malloc_history MyApp <address>                # allocation stack for a block (MallocStackLogging=1)
leaks --atExit -- ./my_cli_tool               # for command-line targets/tests
```

Reading `vmmap --summary`: focus on "Physical footprint" (what jetsam counts) and regions with large DIRTY + SWAPPED sizes. "Image IO" / "CG image" regions growing means decoded bitmaps; fix by downsampling (`CGImageSourceCreateThumbnailAtIndex` with `kCGImageSourceThumbnailMaxPixelSize`) or `UIImage.preparingThumbnail(of:)`. Decoded image memory is width x height x 4 bytes regardless of file size. Pages are 16 KB on Apple silicon; clean pages can be evicted, dirty and compressed pages count against you.

Instruments alternatives: Allocations (with generations/marks), Leaks, VM Tracker, and the Xcode memory graph debugger for retain cycles (purple "!" markers).

## 6. plutil (and PlistBuddy)

```sh
plutil -lint Info.plist PrivacyInfo.xcprivacy          # syntax check
plutil -p Info.plist                                   # human-readable dump
plutil -convert xml1 Settings.plist                    # binary -> XML in place (xml1, not "xm1")
plutil -convert json -o - Info.plist                   # print as JSON (fails on Date/Data values)
plutil -convert swift -o Config.swift Config.plist     # generate Swift literal (newer plutil)
plutil -extract CFBundleIdentifier raw -o - MyApp.app/Info.plist
plutil -replace CFBundleVersion -string 42 Info.plist
plutil -insert LSApplicationQueriesSchemes -array Info.plist
plutil -insert LSApplicationQueriesSchemes -string maps -append Info.plist
plutil -remove UIRequiresFullScreen Info.plist
plutil -type CFBundleURLTypes Info.plist
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist
```

Assert on the built product rather than eyeballing it. `-expect <type>` makes `-extract` fail when the key is missing or has the wrong type, so it works as a check in scripts:
```sh
APP=path/to/Build/Products/Debug-iphonesimulator/MyApp.app
plutil -extract CFBundleURLTypes.0.CFBundleURLSchemes.0 raw -expect string "$APP/Info.plist"   # custom URL scheme
plutil -lint "$APP/PlugIns/MyWidget.appex/Info.plist"
plutil -extract NSExtension.NSExtensionPointIdentifier raw -expect string \
  "$APP/PlugIns/MyWidget.appex/Info.plist"          # e.g. com.apple.widgetkit-extension
ls "$APP"/*.lproj                                   # one folder per shipped language
ls "$APP"/de.lproj                                  # compiled catalog output: Localizable.strings / .stringsdict
```
String Catalogs compile into per-language `.lproj` folders; a language missing there was never translated or not included in the target, whatever the `.xcstrings` file shows.

Inspect a built app's final, merged Info.plist (what actually ships): `plutil -p "$(xcrun simctl get_app_container booted com.example.MyApp app)/Info.plist"`. Check entitlements: `codesign -d --entitlements - MyApp.app`.

## 7. Scheme configuration tips

- Share schemes (Manage Schemes > Shared) so launch args/diagnostics are in git (`xcshareddata/xcschemes`).
- Make purpose schemes by duplicating: "MyApp (es-MX)", "MyApp (Demo Data)", "MyApp (RTL)". Each carries its own args/env vars; nothing leaks to release.
- Run > Options: App Language/Region (pseudolanguages), simulated location (GPX), StoreKit Configuration file for local IAP testing, background fetch launch, Metal API validation, persistent state restoration.
- Run > Info > Launch: "Wait for the executable to be launched" to debug cold launches from quick actions, notifications, URLs, Spotlight.
- Run > Diagnostics: Address Sanitizer, Thread Sanitizer (simulator only, can't combine with ASan), Undefined Behavior Sanitizer, Main Thread Checker, Thread Performance Checker, Zombie Objects, Malloc Scribble/Guard Edges/Stack Logging. They slow the app; enable per investigation or in a dedicated scheme/test plan configuration.
- Test plans: multiple configurations (languages, sanitizers, env vars) run the same tests in each; enable "Code Coverage" and test repetitions ("Run until failure") for flaky tests.
- Build > "Parallelize Build" and "Find Implicit Dependencies" on. Profile > choose the default Instruments template and use the Release configuration.
- Archive uses Release; double-check Release doesn't inherit debug-only Swift flags (`SWIFT_ACTIVE_COMPILATION_CONDITIONS` should not include `DEBUG`).
- CLI: `xcodebuild -scheme MyApp -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -testPlan Smoke test`.

## 8. Development assets and preview content

- Target > General > Development Assets (build setting `DEVELOPMENT_ASSET_PATHS`): folders listed there (Xcode creates "Preview Content") are excluded from archives. Put preview-only asset catalogs, JSON fixtures, and sample models there.
- Never reference development assets from production code paths; the archive build will compile but crash or show blanks at runtime. Keep them behind `#if DEBUG` or only in `#Preview`.
- Load fixtures with `NSDataAsset(name:)` (asset catalog data sets) or `Bundle.main.url(forResource:withExtension:)`.
- Previews: `#Preview("Dark, large text") { ... }` with `.preferredColorScheme`, `.environment(\.dynamicTypeSize, .accessibility3)`; `@Previewable @State` for inline state (Xcode 16+); `PreviewModifier` (iOS 18) to share expensive setup such as an in-memory SwiftData `ModelContainer`; `#Preview(traits: .sizeThatFitsLayout)`.
- Widget previews: `#Preview(as: .systemSmall) { MyWidget() } timeline: { Entry.sample }`.
- Inject mocks via protocols + environment (`.environment(MockStore())`), not global flags, so previews and tests share fixtures.
