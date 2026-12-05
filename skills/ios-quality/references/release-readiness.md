# Release readiness: a pre-submission pass, organized by evidence (checked Dec 2026, Xcode 27.2 / iOS 27.2 SDK)

Run this before uploading a build for review. Each check says **where the evidence comes from**: the source, the built and signed product, a run of the app, or App Store Connect (ASC). Most rejections and post-launch surprises come from things that look fine in source but differ in the built product, or from metadata that doesn't match the binary. Info.plist and privacy-manifest key names below were checked against Xcode 27.2's property-list definitions; App Review policy and ASC behavior can't be verified locally and are marked **verify**: confirm them against the current App Review Guidelines and ASC help before relying on them.

Pair with `verification.md` (inspecting built products, evidence tiers), `frameworks/security-privacy.md` (manifest format, permissions), `ux-patterns.md` section 18 (paywall UX) and `whats-new-ios27.md` section 1 (SDK 27 build requirements).

Apple docs: [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) · [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files) · [Upcoming requirements](https://developer.apple.com/news/upcoming-requirements/) · [App Store Connect Help](https://developer.apple.com/help/app-store-connect/)

## Contents
1. The pass at a glance
2. Where each check can be done
3. SDK and build requirements (iOS 27 SDK)
4. Privacy manifests and required-reason APIs
5. Purpose strings for every permission you request
6. Accounts: sign-in, deletion, demo access
7. Purchases and subscriptions
8. Export compliance
9. Metadata consistency
10. Review notes
11. A scriptable product check

---

## 1. The pass at a glance

**From the built and signed product (Release/archive)**
- [ ] Builds with the SDK ASC currently requires; deployment target is one ASC accepts (**verify** dates on Upcoming Requirements).
- [ ] Info.plist has a launch screen key and a scene manifest (SDK 27 requires both behaviors; see section 3).
- [ ] Every target that touches a required-reason API or collects data ships a `PrivacyInfo.xcprivacy`; every embedded third-party framework has its own.
- [ ] Every permission the app (or an SDK it embeds) requests has a matching, specific `NS…UsageDescription`, localized.
- [ ] `ITSAppUsesNonExemptEncryption` is set deliberately in the app's Info.plist.
- [ ] Entitlements in the signed app and each `.appex` are the production ones (`aps-environment` = production, iCloud containers, App Groups, associated domains).
- [ ] No debug-only behavior ships: test fixtures, mock servers, StoreKit configuration, feature-flag overrides, `_printChanges()`, verbose logging of personal data.

**From running the Release build**
- [ ] Account creation exists → account deletion is reachable in the app, and it actually deletes (section 6).
- [ ] Purchases: buy, cancel, restore, and manage all work; subscription terms are visible before purchase (section 7).
- [ ] The demo account in review notes signs in on a fresh install and reaches every paid or gated feature.
- [ ] Each permission prompt appears only when the user starts the feature that needs it, and denial leaves the app usable.
- [ ] Fresh install and upgrade over the previous release both work (`verification.md` section 6).

**From App Store Connect**
- [ ] Privacy "nutrition label" answers match the manifests and the SDKs you embed.
- [ ] Screenshots exist for each required device size and show the current UI; app name, subtitle, description and what's new describe this binary.
- [ ] In-app purchases and subscriptions are in a submittable state and attached to this version if new (**verify** current flow).
- [ ] Age rating questionnaire, content rights, support and privacy-policy URLs are current and reachable.
- [ ] Review notes and demo credentials are filled in.

## 2. Where each check can be done

| Check | Source / built product | Running the app | Only in ASC or policy |
|---|---|---|---|
| Launch screen key, scene manifest | `plutil -p` on built Info.plist | Launches on iOS 27 | — |
| Privacy manifests | Files present in app, each `.appex`, each framework; reasons match code | — | Nutrition label answers; whether reasons are accepted (**verify** at upload) |
| Purpose strings | Built Info.plist of each target | Prompt text shows and reads well, in each localization | Whether review finds them specific enough (**verify**) |
| Account deletion | Code path exists, calls the server | Deletion completes, signs out, data gone | Policy scope, e.g. regulated industries (**verify**) |
| Restore purchases, subscription terms | Restore button and terms/privacy links in code | StoreKit Testing / sandbox run | Product metadata, pricing, subscription group display names |
| Export compliance | `ITSAppUsesNonExemptEncryption` in built plist | — | Documentation upload when required (**verify**) |
| Screenshots per device slot | — | Captured from the current build | Upload per display size; required sizes (**verify**) |
| Demo account | — | Signs in on a fresh install | Entered in review notes |
| Entitlements | `codesign -d --entitlements -` per binary | Push, iCloud, links work on TestFlight | Capabilities enabled on the App ID |

Rule: a source-only check is static-review tier. Report it as such, and where the row has a "built product" cell, do that check on the archive, not the project.

## 3. SDK and build requirements (iOS 27 SDK)

When you build with the iOS 27 SDK (details and links in `whats-new-ios27.md` section 1):
- **Launch screen**: Info.plist must contain `UILaunchScreen` (or `UILaunchScreens`, `UILaunchStoryboardName`, `UILaunchStoryboards`). A missing launch screen gets the build rejected. An empty `UILaunchScreen` dictionary gives a plain system-background launch screen (**verify** against TN3208 if you rely on it).
- **Scene lifecycle**: apps that don't adopt scenes don't launch. SwiftUI `App` apps have it; UIKit apps need `UIApplicationSceneManifest` and a scene delegate.
- **Resizing**: `UIRequiresFullScreen` no longer opts out of resizing; iPhone apps can run resized (Mirroring, on iPad, foldable). Test narrow and wide windows before submitting.
- **Liquid Glass opt-out** (`UIDesignRequiresCompatibility`) is ignored; the UI must look right with the new design.
- Upload toolchain and minimum deployment target are set by ASC and change over time. As of Dec 2026 uploads need Xcode 26+ / iOS 26 SDK and a deployment target of iOS 13+; the date the iOS 27 SDK becomes mandatory was not yet posted (**verify**).

Check:
```sh
APP=build/MyApp.xcarchive/Products/Applications/MyApp.app
plutil -p "$APP/Info.plist" | grep -E 'UILaunchScreen|UILaunchStoryboard|UIApplicationSceneManifest|UIRequiresFullScreen|UIDesignRequiresCompatibility|MinimumOSVersion'
```

## 4. Privacy manifests and required-reason APIs

A privacy manifest (`PrivacyInfo.xcprivacy`) declares tracking, tracking domains, collected data types and the reasons for using certain APIs. Format and a minimal example are in `frameworks/security-privacy.md`.

Which targets need one:
- The app target, if it (or code compiled into it, including Swift packages built from source) uses a required-reason API or collects data.
- **Each extension** (widget, share, notification service, intents) that does the same. An extension is a separate binary; the app's manifest doesn't cover it (**verify** how ASC aggregates).
- **Each embedded third-party framework/SDK**. SDKs on Apple's list of commonly used SDKs must include a manifest and a signature; upload flags missing ones (**verify** the current list).

Required-reason API categories and the reason codes Xcode 27.2 offers (from Xcode's own plist definitions; choose only reasons that are true for your use):

| Category key | Typical trigger in code | Reason codes |
|---|---|---|
| `NSPrivacyAccessedAPICategoryUserDefaults` | Any `UserDefaults` / `@AppStorage` use | `CA92.1` same app · `1C8F.1` same App Group · `C56D.1` SDK wrapper · `AC6B.1` managed app configuration |
| `NSPrivacyAccessedAPICategoryFileTimestamp` | `creationDate`, `modificationDate`, `contentModificationDateKey`, `stat` | `C617.1` inside app/group container · `3B52.1` files the user provided · `DDA9.1` shown to the user · `0A2A.1` SDK wrapper |
| `NSPrivacyAccessedAPICategorySystemBootTime` | `ProcessInfo.systemUptime`, `mach_absolute_time` | `35F9.1` measure elapsed time · `8FFB.1` timestamp in-app events · `3D61.1` user-initiated bug report |
| `NSPrivacyAccessedAPICategoryDiskSpace` | `volumeAvailableCapacity…Key`, `statfs` | `E174.1` before writing/deleting · `85F4.1` shown to the user · `7D9E.1` user-initiated bug report · `B728.1` health research |
| `NSPrivacyAccessedAPICategoryActiveKeyboards` | `UITextInputMode.activeInputModes` | `3EC4.1` custom keyboard app · `54BD.1` customize UI |

The meaning of each code is summarized from the labels Xcode shows; read Apple's full description before choosing one.

DO
- Grep the code you ship for each trigger, per target, and declare the categories you find. Using `UserDefaults` at all counts.
- Use an App Group reason (`1C8F.1`) in the target that reads shared defaults, not only `CA92.1`.
- Generate the privacy report from the archive (Organizer: right-click the archive, Generate Privacy Report; **verify** the menu name in Xcode 27) and compare it with the nutrition-label answers in ASC.
- Set `NSPrivacyTracking` to true and list `NSPrivacyTrackingDomains` only if you track across other companies' apps or sites; those domains are blocked until the user grants ATT.

DON'T
- Pick a reason because it is "close enough". Wrong reasons are a policy problem, not a build error, so nothing will warn you.
- Assume an SDK's manifest covers your own use of the same API.

## 5. Purpose strings for every permission you request

Rule: for every permission API the shipped binary can call (including SDK code), the target's Info.plist has the matching key, with text that says what the feature does with the data. A missing key crashes at the first request; a vague one is a common rejection (**verify** current review practice).

| API you call | Info.plist key |
|---|---|
| Camera (`AVCaptureDevice`, `UIImagePickerController` camera) | `NSCameraUsageDescription` |
| Microphone, audio recording | `NSMicrophoneUsageDescription` |
| Photo library read (not needed for `PhotosPicker`) | `NSPhotoLibraryUsageDescription` |
| Save to photo library only | `NSPhotoLibraryAddUsageDescription` |
| Location when in use / always | `NSLocationWhenInUseUsageDescription` / `NSLocationAlwaysAndWhenInUseUsageDescription` |
| Contacts | `NSContactsUsageDescription` |
| Calendars (iOS 17+ full or write-only) | `NSCalendarsFullAccessUsageDescription` / `NSCalendarsWriteOnlyAccessUsageDescription` |
| Reminders (iOS 17+) | `NSRemindersFullAccessUsageDescription` |
| Face ID | `NSFaceIDUsageDescription` |
| Bluetooth | `NSBluetoothAlwaysUsageDescription` |
| Motion and fitness | `NSMotionUsageDescription` |
| Speech recognition | `NSSpeechRecognitionUsageDescription` |
| HealthKit read / write | `NSHealthShareUsageDescription` / `NSHealthUpdateUsageDescription` |
| Local network | `NSLocalNetworkUsageDescription` |
| Tracking (ATT) | `NSUserTrackingUsageDescription` |
| AlarmKit | `NSAlarmKitUsageDescription` |

- DO check the reverse too: a purpose string for a permission you never request is a sign of a leftover SDK or feature; remove it or find the caller.
- DO write the string as "what you get": "Scan receipts to add expenses automatically", not "This app needs camera access".
- DO localize purpose strings (`InfoPlist.xcstrings` / `InfoPlist.strings`) in every shipped language.
- DO request at the moment of use, after a user action, and design the denied path (see `frameworks/security-privacy.md`). Reset with `xcrun simctl privacy <udid> reset all <bundle id>` to retest first-run prompts.
- Extensions have their own Info.plist; a widget or notification extension that uses location needs its own key.

## 6. Accounts: sign-in, deletion, demo access

- If the app lets users create an account, it must let them start deleting that account from inside the app (**verify** the current guideline scope and allowed exceptions). Check it end to end on the Release build:
  - [ ] Reachable without hunting: typically Settings or Account → Delete Account.
  - [ ] Explains what will be deleted, active subscriptions (deleting an account doesn't cancel an App Store subscription; link to manage it), and any retention period.
  - [ ] Confirms once, then deletes server-side data, signs out, clears local caches, Keychain items and shared App Group data, and returns to a signed-out state.
  - [ ] Sign in with Apple accounts: also revoke the Apple token server-side (**verify** current requirement and endpoint).
- If the app offers third-party or social login, offer an equivalent privacy-focused login option (Sign in with Apple qualifies) unless an exception applies (**verify**).
- Don't require an account for features that don't need one (**verify** current wording); let users browse before signing up where possible.
- **Demo access for review**: provide a working demo account (username and password in the review notes, never in the binary), or a demo mode reachable without credentials. The account must:
  - [ ] Work on a fresh install, from the review region, without 2FA tied to your phone (or explain how review gets the code).
  - [ ] Have realistic data and access to every paid or gated feature.
  - [ ] Not expire before review finishes.

## 7. Purchases and subscriptions

Behavior and UX are in `ux-patterns.md` section 18 and automated tests in `testing.md` section 11. Release-specific checks:
- [ ] A visible **Restore Purchases** action for non-consumables and subscriptions (StoreKit views: `.storeButton(.visible, for: .restorePurchases)`), calling `AppStore.sync()` only on that tap.
- [ ] Before the purchase button, the paywall shows: what is included, price per period in the user's currency (from `Product.displayPrice`, never hard-coded), trial length and what is charged after it, renewal terms, and links to Terms of Use and the privacy policy (**verify** the exact required elements).
- [ ] The Terms (EULA) and privacy policy links are also in the ASC metadata (**verify** fields).
- [ ] Manage subscription and refund request paths exist in the app.
- [ ] Every product ID the code loads exists in ASC; `Product.products(for:)` returns them all in sandbox/TestFlight (a missing ID silently returns fewer products).
- [ ] The StoreKit configuration file is selected only in the Debug scheme; the archive uses real StoreKit.
- [ ] Digital goods are sold through In-App Purchase unless an allowed exception applies (**verify** for your storefronts).
- [ ] Sandbox or TestFlight purchase run on the final build: buy, kill the app mid-purchase, relaunch (transaction delivered once), restore on a second device.

## 8. Export compliance

- `ITSAppUsesNonExemptEncryption` (Boolean) in the app's Info.plist answers the encryption question for every upload. `NO` fits apps that use only encryption built into the OS (HTTPS/TLS, Keychain, CryptoKit for standard purposes) and qualify for an exemption (**verify** that your use is exempt; it's a legal statement, not a build setting).
- If the app uses non-exempt encryption, set `YES` and provide the documentation ASC asks for; `ITSEncryptionExportComplianceCode` carries the approval code when you have one (**verify** flow).
- Check the built Info.plist, not just the project: generated plists (`INFOPLIST_KEY_…` build settings) can differ by configuration.

## 9. Metadata consistency

The binary, the screenshots and the text must describe the same app.
- [ ] Screenshots come from the current build and show real UI (no features that aren't in this version, no misleading device frames). One set per required display size in ASC; smaller sizes may be derived from larger ones where ASC allows it (**verify** the current required sizes and scaling rules).
- [ ] iPad screenshots exist if the app runs natively on iPad.
- [ ] Localized screenshots and text for each localization you ship, or a deliberate fallback.
- [ ] App name, subtitle and icon match the binary's display name and icon. No pricing claims or other platforms' names in the name or subtitle (**verify**).
- [ ] "What's New" describes this version; no promises about future features.
- [ ] Privacy nutrition label matches section 4; Accessibility Nutrition Labels claim only features tested on the app's main tasks (see `accessibility.md`).
- [ ] Age rating answers reflect user-generated content, web views and links out. If the app has user-generated content, it has reporting and blocking (**verify**).
- [ ] Support URL and privacy-policy URL load (HTTPS, no login wall).

Capture clean screenshots from a dedicated simulator:
```sh
xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl ui booted appearance light
xcrun simctl io booted screenshot screenshots/en/01-home.png
```

## 10. Review notes

Write notes for a reviewer who has never seen the app and has a few minutes:
- Demo credentials or how to enter demo mode (section 6).
- Where to find features that aren't on the first screen, especially purchases, account deletion and anything behind a setting.
- Hardware, location, or external service needed (a paired accessory, a region-limited feature, a server-side flag), and how to see the feature without it (a video link is acceptable for hardware-dependent flows; **verify**).
- Why each sensitive permission is needed, in one line each, matching the purpose strings.
- Anything that changed in response to a previous rejection.

## 11. A scriptable product check

Run against the archive (or the `.ipa` contents) and keep the output with the submission. It is built-product tier: it proves what is in the binary, not what ASC or review will accept.
```sh
APP=build/MyApp.xcarchive/Products/Applications/MyApp.app

# Launch screen, scenes, encryption, versions
plutil -p "$APP/Info.plist" | grep -E 'UILaunch|UIApplicationSceneManifest|ITSAppUsesNonExemptEncryption|CFBundleShortVersionString|CFBundleVersion'

# Purpose strings per binary
for p in "$APP/Info.plist" "$APP"/PlugIns/*.appex/Info.plist "$APP"/Extensions/*.appex/Info.plist; do
  [ -f "$p" ] && { echo "== $p"; plutil -p "$p" | grep -E 'UsageDescription'; }
done

# Privacy manifests: app, extensions, frameworks
find "$APP" -name PrivacyInfo.xcprivacy -print -exec plutil -lint {} \;
ls "$APP/Frameworks"                                   # compare: every third-party framework listed should have a manifest

# Production entitlements on every signed binary
for b in "$APP" "$APP"/PlugIns/*.appex "$APP"/Extensions/*.appex; do
  [ -d "$b" ] && { echo "== $b"; codesign -d --entitlements - "$b" 2>/dev/null | grep -E 'aps-environment|icloud|application-groups|associated-domains'; }
done

# Debug leftovers in the binary
strings "$APP/MyApp" | grep -E -i '\.storekit|localhost|staging|_printChanges' | head
```
- Then run the Release build once on a device from a fresh install: walk sign-up, purchase, restore, account deletion and each permission prompt. Record what you ran and what you saw (`verification.md` section 8), and list the ASC-only items from section 1 as "checked in ASC" or "not checked".
