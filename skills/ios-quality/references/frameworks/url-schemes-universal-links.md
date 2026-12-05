# URL Schemes and Universal Links

Purpose: deep-link into specific app content from the web, other apps, notifications, widgets, and Markdown text, safely.

Min iOS: custom schemes since iPhone OS; Universal Links: 9. AASA `components` format: 13. Scene-based handlers: 13. SwiftUI `.onOpenURL`: 14. Checked against the iOS 27.2 SDK (Dec 2026).

Apple docs: [Supporting universal links](https://developer.apple.com/documentation/xcode/supporting-universal-links-in-your-app) · [Defining a custom URL scheme](https://developer.apple.com/documentation/xcode/defining-a-custom-url-scheme-for-your-app) · [Associated domains](https://developer.apple.com/documentation/xcode/supporting-associated-domains)

Prefer Universal Links (`https://example.com/items/42`) for anything public: they are verified (no scheme hijacking), fall back to your website when the app is not installed, work for SEO/App Clips/sharing. Use a custom scheme (`myapp://`) for internal routing (widgets, notifications, Markdown links) and app-to-app callbacks.

## Checklist

- [ ] Custom scheme registered in target Info > URL Types (`CFBundleURLTypes`: identifier in reverse DNS, scheme, role Editor/Viewer). Only register schemes you handle.
- [ ] One router: parse with `URLComponents` (`host`, `path`, `queryItems`) into a typed `enum Route`, reject anything unknown. Same router handles schemes, universal links, widgets, notifications, Spotlight, quick actions and Handoff, so every entry point resolves identically.
- [ ] Treat every incoming URL as untrusted input: validate IDs, lengths, and types; never perform destructive or privileged actions (delete account, payments, sending messages) directly from a URL; require in-app confirmation.
- [ ] SwiftUI: `.onOpenURL { url in router.handle(url) }` (receives both schemes and universal links). UIKit scenes: `scene(_:openURLContexts:)` and `scene(_:continue:)` for `NSUserActivityTypeBrowsingWeb`, plus `connectionOptions.urlContexts` / `.userActivities` on cold launch.
- [ ] Each delivered route is consumed once: store it as a pending value, navigate, then clear it. A route that lingers in state replays on the next view rebuild or scene reconnect, and a repeated tap on the same link must focus the existing destination instead of pushing a second copy.
- [ ] Cold and warm delivery end in the same place: the same link opened while the app is terminated and while a scene is already showing other content lands on one destination, once, through the same scene-owned navigation state. Unknown, malformed or deleted-item routes fall back cleanly without discarding the user's current screen.
- [ ] Universal Links: Associated Domains capability with `applinks:example.com` (add `webcredentials:` too for password AutoFill).
- [ ] Host `apple-app-site-association` at `https://example.com/.well-known/apple-app-site-association`: valid JSON, no file extension, served over HTTPS with a valid certificate, no redirects.
- [ ] Use the `components` format with `appIDs` (`TEAMID.bundle.id`) and path/query/fragment patterns; exclude paths that should stay on the web (`"exclude": true`).
- [ ] Opening others' apps: `UIApplication.shared.open(url)` / SwiftUI `@Environment(\.openURL)`, and handle the failure (`open(_:options:completionHandler:)` reports `false`; `openURL` takes a completion too). `canOpenURL(_:)` is deprecated in iOS 27 ("check first, then open" is no longer the recommended pattern); if you still call it for older targets, its schemes must be listed in `LSApplicationQueriesSchemes` (limit 50).
- [ ] Document public schemes/paths for partners; use standard schemes for system actions: `mailto:`, `tel:`, `sms:`, `facetime:`, `maps:` / Apple Maps universal links.
- [ ] Markdown in `Text` (`"[Settings](myapp://settings)"`) routes through `openURL`; override with `.environment(\.openURL, OpenURLAction { url in ... .handled })` to keep it in-app.

## Gotchas

- Two apps claiming the same custom scheme: which one opens is undefined. Anyone can call (and impersonate) your scheme, which is why destructive handlers are a security bug.
- `scene(_:openURLContexts:)` is not called on cold launch; the URL is only in `connectionOptions.urlContexts` in `willConnectTo`. Classic missed-deep-link bug.
- Universal links do not open the app when the user types the URL in Safari's address bar, or navigates within the same domain in Safari; they work from taps in other apps/domains (Notes, Messages, Mail). Long-pressing and choosing "Open in Safari" disables them for that domain until the user re-enables via the banner.
- Apple fetches AASA through its CDN, not directly from your server at install time; changes can take a while to propagate. For development, use `applinks:example.com?mode=developer` plus the device's Developer settings "Associated Domains Development" to fetch directly (verify setting name).
- `open(_:options:)` with `[.universalLinksOnly: true]` opens only if an app handles the link (returns false otherwise), useful to avoid bouncing to Safari.
- Look query items up by name, never by position: `?id=4&tab=notes` and `?tab=notes&id=4` must route identically, and senders (web pages, marketing tools, other apps) reorder or add parameters freely.
- `URLComponents` percent-decodes `queryItems` values; don't decode twice. Use `URL(string:)` failure as invalid input, not a crash (`!`).
- In SwiftUI, if both `.onOpenURL` and `.onContinueUserActivity(NSUserActivityTypeBrowsingWeb)` exist, verify which receives universal links on your target OS; keep one path.
- Multi-window: use `.handlesExternalEvents(matching:)` (SwiftUI) or `targetContentIdentifier` to choose which window handles a link, or iPad may open a new window each time.

## Snippet

```swift
enum Route: Equatable { case item(UUID), settings, search(String) }

struct DeepLinkParser {
    func route(for url: URL) -> Route? {
        guard let comps = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let segments: [String]
        switch comps.scheme {
        case "myapp": segments = [comps.host ?? ""] + comps.path.split(separator: "/").map(String.init)
        case "https" where comps.host == "example.com": segments = comps.path.split(separator: "/").map(String.init)
        default: return nil
        }
        switch segments.first {
        case "items": return segments.dropFirst().first.flatMap(UUID.init(uuidString:)).map(Route.item)
        case "settings": return .settings
        case "search":
            guard let q = comps.queryItems?.first(where: { $0.name == "q" })?.value, q.count <= 200 else { return nil }
            return .search(q)
        default: return nil
        }
    }
}
```

AASA:

```json
{ "applinks": { "details": [ {
    "appIDs": ["ABCDE12345.com.example.app"],
    "components": [ { "/": "/items/*" }, { "/": "/search", "?": { "q": "?*" } },
                    { "/": "/admin/*", "exclude": true } ] } ] },
  "webcredentials": { "apps": ["ABCDE12345.com.example.app"] } }
```

## Testing/debugging

- `xcrun simctl openurl booted "myapp://items/3F2504E0-4F89-11D3-9A0C-0305E82C3301"` (also works with https universal links). Run with the app killed to test cold launch.
- Fuzz the router in unit tests: unknown hosts, missing params, huge strings, bad UUIDs, reordered and extra query items.
- Open the same link twice in a row, once cold and once warm on a different screen; expect a single destination each time, with nothing duplicated on the navigation stack.
- Validate the AASA: `curl -i https://example.com/.well-known/apple-app-site-association` (check 200, no redirect, JSON content type); Apple's CDN copy: `curl https://app-site-association.cdn-apple.com/a/v1/example.com` (verify).
- macOS `swcutil` can show associated-domain state for local debugging (verify flags with `swcutil help`).
- On device: paste the link in Notes and tap it; check Settings > Developer > Universal Links diagnostics (verify).
