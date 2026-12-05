# App Clips

Purpose: a tiny, instantly-launched slice of your app that completes one task (pay, order, rent, check in) without installing the full app.
Min iOS: 14. Size limits grew over releases (roughly 10 MB → 15 MB in iOS 16 → up to 100 MB in iOS 17 for clips invoked only digitally and targeting iOS 17+; verify current numbers in App Store Connect docs).

Apple docs: [App Clips](https://developer.apple.com/documentation/appclip) · [HIG: App Clips](https://developer.apple.com/design/human-interface-guidelines/app-clips)

## Pieces

1. The containing full app (the clip ships inside its submission).
2. The App Clip target (same codebase, separate bundle id `<app-id>.Clip`).
3. App Clip experiences: the default one, plus advanced experiences (URL prefixes) registered in App Store Connect, and `appclips:` entries in your `apple-app-site-association` for your own domain.
Entry points: App Clip Codes and NFC, QR codes, Safari Smart App Banner, Messages links, Maps place cards, Spotlight/Siri suggestions.

## Checklist

- [ ] One clip target; branch on the invocation URL instead of creating several clips.
- [ ] Read the URL from the browsing-web user activity: SwiftUI `.onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { $0.webpageURL }`; UIKit scenes: `scene(_:willConnectTo:options:)` (`connectionOptions.userActivities`) for cold launch and `scene(_:continue:)` while running.
- [ ] Parse with `URLComponents(url:resolvingAgainstBaseURL:)` and `queryItems`; handle unknown/missing params gracefully (show a generic entry screen).
- [ ] Add `APPCLIP` to the clip target's Active Compilation Conditions; guard clip-incompatible code with `#if !APPCLIP ... #endif`.
- [ ] Keep the task under a minute: no sign-up wall. Use Sign in with Apple and Apple Pay.
- [ ] After the task, offer the full app with `.appStoreOverlay(isPresented:) { SKOverlay.AppClipConfiguration(position: .bottom) }`.
- [ ] Move data to the full app through a shared App Group container (and Sign in with Apple credential state), not by assuming the clip persists.
- [ ] Configure AASA `appclips` key and associated domains (`appclips:yourdomain.com`) on the clip target.
- [ ] Register advanced experiences in App Store Connect with title, subtitle, header image, action verb.
- [ ] Measure size with an App Thinning Size Report before every release.

## Gotchas

- The full app must handle the same URLs: once installed, the full app replaces the clip for those links. Share the routing code between targets.
- The system deletes the clip and its data (including keychain and container data) after a period of non-use. Treat everything in the clip as temporary.
- Unavailable/restricted in clips: HealthKit, background tasks beyond basics, long-term notifications, and access to other apps' data; CloudKit public database is read-only and private DB is unavailable (verify for your SDK). Check Apple's "Choosing the right functionality for your App Clip" list before adding a framework.
- Notifications: clips can request ephemeral notification permission (8 hours) via `NSAppClip` → `NSAppClipRequestEphemeralUserNotification` in Info.plist; no prompt needed.
- Location confirmation for physical codes: `NSAppClipRequestLocationConfirmation` + `APActivationPayload.confirmAcquired(in:)` verifies the user is actually at the place (no full location permission).
- Dependencies leak in: every package linked to the clip target counts against size. Audit what the clip target links, not the app.
- The book's sample has `#end`; the directive is `#endif`.
- The AASA file must be served over HTTPS without redirects, `Content-Type: application/json`; Apple fetches it via its CDN, so changes can take time to propagate (use the `?mode=developer` associated-domain suffix during development).

## Size reduction

- SF Symbols and vector (PDF/SVG) assets instead of bitmap sets; asset catalogs for slicing.
- Compressed audio (AAC); stream larger media.
- Apple frameworks over third-party (Codable instead of JSON libraries; URLSession instead of networking SDKs).
- Remove stray resources (READMEs, sample JSON, unused fonts) from the clip's Copy Bundle Resources.

## Snippet

```swift
@main
struct OrderClip: App {
    @State private var route: ClipRoute = .home
    @State private var showFullApp = false

    var body: some Scene {
        WindowGroup {
            ClipRootView(route: route, onFinished: { showFullApp = true })
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    guard let url = activity.webpageURL,
                          let items = URLComponents(url: url, resolvingAgainstBaseURL: true)?.queryItems
                    else { return }
                    route = ClipRoute(queryItems: items) ?? .home
                }
                .appStoreOverlay(isPresented: $showFullApp) {
                    SKOverlay.AppClipConfiguration(position: .bottom)
                }
        }
    }
}
```

## Testing/debugging

- Clip scheme → Run → Environment Variables: `_XCAppClipURL = https://example.com/order?store=12` simulates an invocation.
- Device: Settings → Developer → App Clips Testing → Local Experiences, register a URL prefix to test from Safari, Messages, QR, NFC without App Store Connect.
- Validate AASA download with `swcutil dl -d example.com` (macOS) and check the associated domains diagnostics in Developer settings.
- Size: archive the app, Distribute → Development (or Ad Hoc), enable App Thinning "All compatible device variants", then read `App Thinning Size Report.txt` for the clip's uncompressed size.
- TestFlight supports App Clip experiences per build (configure invocation URLs in TestFlight).
