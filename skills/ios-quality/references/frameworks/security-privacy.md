# Security and Privacy

Purpose: collect the minimum, process on device where possible, be transparent, store secrets correctly, and pass App Review privacy requirements.

Min iOS: Keychain/LocalAuthentication: all supported versions. ATT: 14.5. Privacy manifests: required for App Store submissions since May 2024 (Xcode 15+).

Apple docs: [Security](https://developer.apple.com/documentation/security) · [App Tracking Transparency](https://developer.apple.com/documentation/apptrackingtransparency) · [HIG: Privacy](https://developer.apple.com/design/human-interface-guidelines/privacy)

## Checklist

- [ ] Every protected resource has an Info.plist purpose string that names the concrete benefit (`NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, `NSPhotoLibraryAddUsageDescription`, `NSLocationWhenInUseUsageDescription`, `NSMicrophoneUsageDescription`, `NSContactsUsageDescription`, `NSFaceIDUsageDescription`, `NSUserTrackingUsageDescription`, ...). A missing string crashes on access.
- [ ] Check authorization status at every access, not once at launch; users revoke in Settings at any time. Handle `.notDetermined`, `.denied`/`.restricted`, `.limited` (Photos, Contacts iOS 18) distinctly.
- [ ] Centralize each permission in one small type (status + request + "open Settings" path) with a mockable protocol for previews/tests.
- [ ] Ask in context with a reason; for "denied" show a different message plus a button to `UIApplication.openSettingsURLString`.
- [ ] Prefer permissionless pickers: `PhotosPicker` (no photo permission), `ContactAccessButton`/limited access (iOS 18), `PasteButton` (avoids paste prompt), `CLLocationButton`/`LocationButton` for one-off location.
- [ ] Secrets (tokens, passwords, keys) in the Keychain, never `UserDefaults`, plist, or files. Choose `kSecAttrAccessible` deliberately (e.g. `AfterFirstUnlockThisDeviceOnly` for background-refreshed tokens).
- [ ] Text fields set `textContentType` (`.username`, `.password`, `.newPassword`, `.oneTimeCode`, `.emailAddress`, `.telephoneNumber`, `.fullStreetAddress`...) and passwords use `SecureField`. Add `webcredentials:` associated domain for password AutoFill/saving.
- [ ] Biometric unlock starts from a user action (button), not automatically on appear; provide passcode fallback or an alternative.
- [ ] Hide sensitive content when the scene is not active (app switcher snapshot): blur on `scenePhase != .active`; mark views `.privacySensitive()` for widgets/Lock Screen redaction.
- [ ] Ship `PrivacyInfo.xcprivacy` in the app target (and each extension/framework that needs one); declare required-reason APIs and collected data. Verify the generated Privacy Report matches your App Store privacy "nutrition label".
- [ ] ATT: only call `ATTrackingManager.requestTrackingAuthorization` if you actually track across apps/sites; don't gate features on the answer.
- [ ] Audit third-party SDKs (especially analytics/ads): what they collect, their privacy manifests and signatures. Send generated IDs, not emails.
- [ ] In-app account deletion if the app supports account creation (App Review 5.1.1(v)); offer data export where practical.
- [ ] Provide in-app tracking/analytics toggles with a plain-language explanation.
- [ ] App Transport Security stays on; any `NSAppTransportSecurity` exception is narrowly scoped and justified.

## Gotchas

- Keychain items survive app deletion. If "fresh install" must mean signed out, store a first-run flag in `UserDefaults` and wipe your Keychain items when it is absent.
- `SecItemAdd` returns `errSecDuplicateItem` if the item exists; implement upsert (`SecItemUpdate` on duplicate). Always check `OSStatus` and log `SecCopyErrorMessageString`.
- Sharing Keychain items with extensions/widgets requires a Keychain Sharing access group (`kSecAttrAccessGroup`) on both targets.
- LocalAuthentication alone is a UI gate: a jailbroken/instrumented process can skip it. For real protection, store the secret with `SecAccessControlCreateWithFlags(... .biometryCurrentSet ...)` so the Keychain itself requires biometry.
- Policy mismatch: checking `canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics)` then evaluating `.deviceOwnerAuthentication` (passcode fallback allowed) is inconsistent; pick one and check the same policy. Read `context.biometryType` for the right label/icon (Face ID / Touch ID / Optic ID).
- HealthKit: `authorizationStatus(for:)` reports only write (sharing) permission. Read permission is deliberately hidden; a denied read looks like "no data". Design for empty results.
- ATT prompt does not show if requested before the app is active (e.g. in `didFinishLaunching`); call after the first scene becomes active. Without authorization the IDFA is all zeros.
- Privacy manifest required-reason APIs (verify current list/codes in Apple's docs): categories `NSPrivacyAccessedAPICategoryUserDefaults` (commonly `CA92.1`), `NSPrivacyAccessedAPICategoryFileTimestamp` (e.g. `C617.1`), `NSPrivacyAccessedAPICategorySystemBootTime` (e.g. `35F9.1`), `NSPrivacyAccessedAPICategoryDiskSpace` (e.g. `E174.1`), `NSPrivacyAccessedAPICategoryActiveKeyboards`. Using `UserDefaults` at all counts.
- Manifest top-level keys: `NSPrivacyTracking` (Bool), `NSPrivacyTrackingDomains` ([String]), `NSPrivacyCollectedDataTypes` ([dict]), `NSPrivacyAccessedAPITypes` ([dict with `NSPrivacyAccessedAPIType` + `NSPrivacyAccessedAPITypeReasons`]). If `NSPrivacyTracking` is true, listed tracking domains are blocked until the user grants ATT.
- SDKs on Apple's "commonly used third-party SDKs" list must ship their own manifest and be signed; outdated versions get flagged at upload (verify the current list).
- Sign in with Apple: if you offer third-party/social login, App Review requires an equivalent privacy-focused login option (guideline 4.8, revised 2024; verify current wording).
- Pasteboard reads (`UIPasteboard.general.string`) trigger a system "Allow Paste" prompt (iOS 16+). Use `PasteButton` or check `hasStrings`/`detectPatterns` first.
- Logging: `Logger` interpolations are `.private` by default for dynamic strings; don't mark PII `.public`.

## Snippet

```swift
struct KeychainError: Error { let status: OSStatus }

/// Stores a small secret for one account; upserts so a second save replaces the first.
func storeSecret(_ secret: Data, for account: String, in service: String) throws {
    let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword,
        kSecAttrService: service,
        kSecAttrAccount: account,
    ]
    let values: [CFString: Any] = [
        kSecValueData: secret,
        kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, // never in backups to other devices
    ]

    switch SecItemUpdate(item as CFDictionary, values as CFDictionary) {
    case errSecSuccess:
        return
    case errSecItemNotFound:
        let added = SecItemAdd(item.merging(values) { _, new in new } as CFDictionary, nil)
        guard added == errSecSuccess else { throw KeychainError(status: added) }
    case let other:
        throw KeychainError(status: other)
    }
}

func unlock() async -> Bool {
    let context = LAContext()
    var error: NSError?
    guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return false }
    return (try? await context.evaluatePolicy(.deviceOwnerAuthentication,
                                              localizedReason: "Unlock your journal")) ?? false
}
```

Minimal `PrivacyInfo.xcprivacy` (property list):

```xml
<dict>
  <key>NSPrivacyTracking</key><false/>
  <key>NSPrivacyCollectedDataTypes</key><array/>
  <key>NSPrivacyAccessedAPITypes</key>
  <array>
    <dict>
      <key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategoryUserDefaults</string>
      <key>NSPrivacyAccessedAPITypeReasons</key><array><string>CA92.1</string></array>
    </dict>
  </array>
</dict>
```

## Testing/debugging

- `xcrun simctl privacy booted grant|revoke|reset <service> com.example.MyApp` (services include `photos`, `contacts`, `location`, `microphone`, `calendar`, `reminders`; run `xcrun simctl help privacy` for the list). Revoke while running to test the "lost access" path.
- Simulator Face ID: Features > Face ID > Enrolled, then Matching Face / Non-matching Face.
- Xcode Organizer: right-click an archive > Generate Privacy Report to see the aggregated manifests.
- `plutil -lint PrivacyInfo.xcprivacy` catches malformed manifests.
- Inspect app-switcher snapshots by backgrounding the app with sensitive content on screen.
- Instruments "Network" / Charles-style proxy to confirm what SDKs send.
