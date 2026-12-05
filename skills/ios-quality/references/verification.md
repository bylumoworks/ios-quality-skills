# Verification: reproduce it, find the target that owns it, prove the fix

Use this when something "works on my machine", works only when run from Xcode, shows up in previews but not on device, or when you need to turn a review finding into a reproducible check. Pair with `debugging-toolbox.md` for the individual commands.

Open only the section for your problem (search for its heading); section 7 maps each kind of claim to the evidence that proves it.

## Contents
1. State the observable result first
2. Identify the build that owns the behavior
3. Inspect what was actually built
4. Behavior that exists only in the scheme
5. Target-boundary problems (table)
6. Testing the consequence: a checklist of variations
7. Evidence tiers: what each kind of check proves (and the claim → evidence table)
8. Reporting

---

## 1. State the observable result first

Write the check as something a person can see, not as configuration. "Tapping a shared link to note 42 opens note 42 once, in the window that received it" is testable. "Universal links are configured" is not. Every fix and every review finding should end in a check of this kind.

## 2. Identify the build that owns the behavior

Before editing, establish:
- **Workspace or project** the team actually opens (`*.xcworkspace` wins over `*.xcodeproj` when both exist; SPM-only packages have neither).
- **Scheme and target**: `xcodebuild -list` shows them. Two schemes with similar names can build different targets — open the `.xcscheme` XML (`xcshareddata/xcschemes/`) and check `BlueprintName`.
- **Configuration** (Debug/Release/custom) and **run destination** (simulator vs device; some features — App Clip invocation, Handoff, Pencil, push delivery, NFC, some camera paths — need hardware).
- **Which target compiles the file**: a Swift file visible in the navigator may not be a member of the widget/extension target. Check target membership (or, in Xcode 16+ synchronized folders, the folder's target and exceptions).
- **Effective build settings**: `xcodebuild -showBuildSettings -scheme <S> -configuration <C> | grep -E 'IPHONEOS_DEPLOYMENT_TARGET|SWIFT_VERSION|PRODUCT_BUNDLE_IDENTIFIER|INFOPLIST|CODE_SIGN_ENTITLEMENTS'`.

## 3. Inspect what was actually built

Source settings and the built product can disagree (generated Info.plist keys, merged plists, per-configuration entitlements).
- Built Info.plist: `plutil -p <Product>.app/Info.plist` (and `<Product>.app/PlugIns/<Ext>.appex/Info.plist` for extensions). Look for scene manifest, URL types, document types, `NSExtension` activation rule, purpose strings (`NS…UsageDescription`), `NSUserActivityTypes`.
- Signed entitlements: `codesign -d --entitlements - <Product>.app` (and each `.appex`). Check App Groups, associated domains, `aps-environment` (development vs production), iCloud containers, keychain groups — they must match across app and extensions that share data.
- Embedded targets: does `<Product>.app/PlugIns/` (or `Extensions/`) contain the widget/extension at all? If not, the "Embed" build phase is missing.
- Products path: `xcodebuild -showBuildSettings … | grep -E '^ *BUILT_PRODUCTS_DIR'`, or Xcode → Product → Show Build Folder.

## 4. Behavior that exists only in the scheme

If it works when launched from Xcode but not from the Home Screen (or the reverse), inspect the scheme's **Run** action before touching code:
- **Arguments passed on launch**: `-Key value` pairs override `UserDefaults` for that launch only and can shadow a saved preference or a feature flag. Localization switches (`-AppleLanguages`, `-AppleLocale`, pseudolanguages) live here too.
- **Environment variables**: read via `ProcessInfo.processInfo.environment`; often select fixtures, mock servers or debug behavior. `_XCAppClipURL` drives App Clip invocation in the simulator.
- **Options tab**: StoreKit configuration file (purchases are local and fake), simulated location, app language/region, background fetch, time-zone override (verify where your Xcode shows it), "Allow Location Simulation".
- **Diagnostics tab**: sanitizers, Main Thread Checker, malloc options — these change timing and memory behavior.
- The **Profile** and **Test** actions can use different configurations and arguments from **Run**.

To test without scheme inputs, stop the app in Xcode and launch it from the Home Screen (or `xcrun simctl launch booted <bundle id>`). Keep test-only fixtures, entitlements and mock services in Debug/test configurations so they can't ship.

## 5. Target-boundary problems

| Symptom | Likely cause | Check end to end |
|---|---|---|
| Widget previews fine but isn't in the gallery | Widget not returned by the active `WidgetBundle` (`@main`), duplicate `kind`, file not in the extension target, unsupported family, or extension not embedded in the app | Install and launch the containing app once, then search for the widget in the gallery. For interactive widgets, run the button with the app terminated and confirm the state persisted (App Group store) |
| Widget shows stale or placeholder data | Extension can't read the app's store (App Group missing on one side), no `reloadTimelines(ofKind:)` after writes, or relying on frequent refreshes the budget won't grant | Change data in the app, background it, check the widget; repeat with the app terminated |
| Share/action extension never returns to the host | `completeRequest(returningItems:)` / `cancelRequest(withError:)` not called on every path, or called twice; SwiftUI form hosted without proper child-VC containment so its buttons can't reach the extension context | From a real host (Photos, Safari): complete once, reopen and cancel, try an unsupported item. Each attempt returns to the host exactly once |
| Extension doesn't appear in the share sheet | `NSExtensionActivationRule` doesn't match the shared types/counts; a `TRUEPREDICATE` rule is rejected at review | Share each supported type and an unsupported one; check the built `.appex` Info.plist |
| App Clip opens the wrong content | Scheme targets the wrong Clip target; URL parsing depends on query parameter order or ignores unknown IDs | Set `_XCAppClipURL` in the Clip scheme; reorder parameters; try an unknown ID; then a Local Experience on hardware |
| Universal link opens Safari instead of the app | AASA not served (HTTPS, correct content type, no redirects), associated-domains entitlement missing in the signed product, path not matched, or the link was tapped from the same domain | Tap the link from Notes/Messages on a fresh install; check the signed entitlements; developer mode (`?mode=developer`) for local testing (verify) |
| Push works in Debug but not TestFlight | `aps-environment` is `development` in Debug and `production` in distribution; server sends to the wrong APNs environment | Inspect the signed entitlement of each build; send to the matching environment |
| App Intent / App Shortcut not offered by Siri or Shortcuts | Intent not in the app target that owns the `AppShortcutsProvider`, phrases missing the app name token, metadata not extracted (build log), or the app never launched after install | Launch once, open Shortcuts, search the app; run the intent with the app terminated |
| Works on simulator, crashes on device (or vice versa) | Missing usage-description key (crash on first permission request), file-system case sensitivity, architecture-specific code, hardware capability absent | Read the crash log; compare built Info.plist purpose strings with the APIs called |
| CloudKit works in Xcode, fails in TestFlight | Xcode builds use the Development environment; TestFlight/App Store use Production, where the schema wasn't deployed | Deploy schema, then round-trip create/edit/delete on a TestFlight build |
| Preview shows assets that are missing on device | Assets live in Development Assets / preview content, which is excluded from release builds | Run a Release build on device |

## 6. Testing the consequence: variations to try

Pick the ones the flow actually exercises; each targets a promise the UI makes.
- **Undo/redo**: delete a middle item, undo (returns to the *same position*), redo, then make a new edit (redo cleared).
- **Interrupted work**: cancel halfway; dismiss a sheet with a dirty draft; background the app mid-save; kill it from Xcode and relaunch.
- **Asynchrony**: slow or failing network (Network Link Conditioner); change the query or selection before the response arrives — the old response must not win; tap a button twice quickly — no duplicate writes.
- **Accessibility**: repeat the task using only VoiceOver (on hardware, turn on Screen Curtain so the screen is dark), then with Voice Control and its "Show names" overlay, then with Switch Control; also at the biggest accessibility text size on the smallest supported screen, and with Reduce Motion and Increase Contrast turned on.
- **Identity**: two windows on different items (iPad); rename/delete an item that a widget, Spotlight entry or quick action still points to; sign out or switch accounts with pending work.
- **Locale**: a right-to-left language plus large text; a locale with different units, decimal separators and date order; long German/Finnish strings.
- **Cold entry**: open the feature from a link, notification, widget, Spotlight result or quick action while the app is not running.
- **Upgrade and migration**: install the previous released build (or copy its data container into a clean install), create real data in it, then install the new build over it without deleting. Relaunch and confirm record counts and stable IDs match, settings and sign-in survived, and a write interrupted mid-save (kill during save, then upgrade) is either completed or cleanly rolled back. Check a fresh install as a separate pass: an upgrade passing says nothing about first launch with no data, and vice versa. Copy a container with `xcrun simctl get_app_container <udid> <bundle id> data`.

## 7. Evidence tiers: what each kind of check proves

Every claim belongs to the tier that actually produced it. Passing one tier says nothing about the tiers below it in the table: a clean compile is not runtime proof, and a passing simulator test is not device or storefront proof.

| Tier | Proves | Does not prove |
|---|---|---|
| Static review (reading code, plists, project settings) | API choice, control flow, target membership, keys present in source | That it compiles, lays out, keeps focus, or gets delivered by the OS |
| Unit tests | Deterministic logic: parsing, routing, race guards, undo/redo, calendar math, migration transforms | Rendering, real file-system upgrades, system delivery, device behavior |
| Simulator build + built-product inspection (`plutil`, `codesign`, `PlugIns/`, `.lproj`) | Targets compile for the SDK, extensions are embedded, merged plist keys, URL schemes and compiled localizations are present | Widget gallery registration, real push or universal-link delivery, release signing |
| Simulator UI tests + `performAccessibilityAudit()` | Visible controls, labels and values, reachability at large text, navigation state, link routing | Real VoiceOver speech and timing, Switch Control hardware, haptics, camera, thermal and battery behavior |
| Physical device | VoiceOver order and speech, Screen Curtain pass, real-screen Dynamic Type, hardware features, App Clip invocation, in-place upgrade over a prior install | What the public App Store currently shows |
| Live App Store check | Public listing per locale, screenshots per device class, the version customers actually get | Nothing beyond the locale and device class you actually looked at; check each separately |

Rules:
- Never report a check as passed unless you ran it and saw it pass. "Should work", "builds fine" and "not run" are different results, and must be written as such.
- Missing, conflicting or partial evidence is not a pass. A draft in a dashboard is not the live listing; a preview or `simctl openurl` is not a Home Screen tap.
- The table is not a ladder to climb. "Higher" is not "better": pick the check that actually exercises the claim, as below.

### Claim → the evidence that tests it

| Kind of claim | Start with | Widen when |
|---|---|---|
| Date/time logic (recurrence, DST, "yesterday") | A unit test with a fixed calendar, time zone and dates on both sides of the change | The stored value is right but the screen shows the wrong day → add a UI test |
| A control clipped or unreachable at large text | Open the affected screen in a narrow width at the largest accessibility size; check the control is visible *and* tappable (UI test tap, not just a screenshot) | The fix is in a shared component → repeat on the other critical screens that use it |
| Undo / restore order | A unit test that checks the restored item's identity and position, after the list changed in between | The UI wires its own undo path → UI test with the system undo command |
| Data migration / schema change | Open a fixture store from the previous version, migrate, relaunch, compare record counts, IDs and relationships | Any loss or mismatch → test every supported upgrade path |
| Lost work (draft discarded) | A UI test that edits, attempts dismissal (swipe and Close), and checks the draft survives until explicitly discarded | Same guard used by several editors → one test per editor type, or a shared-component test |
| VoiceOver label / value / traits | UI test reading `label`/`value`, plus `performAccessibilityAudit()` | Spoken order, focus moves and timing → physical device with VoiceOver (keep the claim open until then) |
| Performance (hitch, hang, launch) | A trace of the specific interaction on a representative build | Device-only effects (thermal, real GPU) → device trace; simulator numbers don't transfer |
| Works only from Xcode | Launch from the Home Screen / `simctl launch` without scheme inputs; inspect the built product | Signing/entitlement differences → install a distribution-signed build |

Prefer the narrowest check that would fail if the claim were false. Run it once against the unfixed code when you can, so you know it detects the bug.

## 8. Reporting

Use this shape for every review or fix:
1. **Expected vs observed**: what should happen, what did happen, with file paths and symbol names.
2. **Commands and environment**: the exact commands run; Xcode version, simulator or device model and OS, scheme, configuration, relevant settings.
3. **Results**: pass/fail with counts (e.g. "42 tests, 0 failures"), plus paths to logs and `.xcresult` bundles.
4. **Still unverified**: every boundary not yet crossed (hardware, account, entitlement, server, live storefront), named explicitly.

Point to the earliest step where behavior diverged from expectations, and give the check that proves the repair. Tag each result with its tier from section 7 (typecheck, unit/UI test, simulator, device), and list what still needs hardware, an account, a paid developer program feature or a server.
