# Safari Services (SFSafariViewController, ASWebAuthenticationSession)

Purpose: show external web pages in-app with Safari's UI, privacy, AutoFill, and Reader, instead of building a custom browser.

Min iOS: 9 (SFSafariViewController). `ASWebAuthenticationSession`: 12. SwiftUI `WebView`/`WebPage` (WebKit for SwiftUI): 26.

Apple docs: [Safari Services](https://developer.apple.com/documentation/safariservices) · [Authentication Services](https://developer.apple.com/documentation/authenticationservices) · [WebKit](https://developer.apple.com/documentation/webkit)

## Choosing

| Need | Use |
|---|---|
| Open an external article/link, keep user in app | `SFSafariViewController` (modal) |
| Let the user leave to Safari | `openURL` / `UIApplication.shared.open` |
| OAuth / SSO sign-in | `ASWebAuthenticationSession` |
| Web content as part of your own UI (help pages you control, embedded rich content) | `WKWebView` / SwiftUI `WebView` (iOS 26) |

## Checklist

- [ ] Present `SFSafariViewController` modally (`present`, or SwiftUI `.sheet` / `.fullScreenCover` with `.ignoresSafeArea()`).
- [ ] Never push it on a navigation stack or put it behind a `NavigationLink`: it has its own toolbar, producing double bars and broken back behavior.
- [ ] Only pass `http`/`https` URLs; other schemes throw an exception at init. Validate user-entered URLs first.
- [ ] Configure via `SFSafariViewController.Configuration` (`entersReaderIfAvailable`, `barCollapsingEnabled`) and `dismissButtonStyle` (`.done`, `.close`, `.cancel`).
- [ ] If tinting, use `preferredControlTintColor` / `preferredBarTintColor` with legible contrast; the system may ignore them (and they look out of place with iOS 26 Liquid Glass bars, so consider leaving defaults).
- [ ] Use `SFSafariViewControllerDelegate` (`safariViewControllerDidFinish`, `didCompleteInitialLoad`) via a Coordinator in SwiftUI to clean up state.
- [ ] URL entry fields: `.textContentType(.URL)`, `.keyboardType(.URL)`, `.textInputAutocapitalization(.never)`, `.autocorrectionDisabled()`, an example placeholder, and `.onSubmit`.
- [ ] Use `ASWebAuthenticationSession` for login (never SFSafariViewController or WKWebView for third-party OAuth; providers like Google block embedded web views).

## Gotchas

- SFSafariViewController does not share cookies/website data with Safari (since iOS 11); each app has its own isolated store. Don't plan on "already signed in from Safari".
- You can't read the page, inject JS, or observe navigation. Hiding or obscuring the controller to sniff activity violates App Review guidelines.
- `prewarmConnections(to:)` returns an `SFSafariViewController.PrewarmingToken`; keep it alive or the prewarm is cancelled. Only worth it for slow origins you're about to open.
- `ASWebAuthenticationSession` needs a `presentationContextProvider` (UIKit) and is kept alive by you; SwiftUI has `@Environment(\.webAuthenticationSession)` (iOS 16.4+) with an async `authenticate(using:callbackURLScheme:)`. Set `prefersEphemeralWebBrowserSession = true` to skip the "wants to use ... to sign in" alert and shared cookies. iOS 17.4+ supports HTTPS callbacks via `ASWebAuthenticationSession.Callback` (`.https(host:path:)`, `.customScheme(_:)`).
- Making `URL` `Identifiable` with a fresh `UUID()` per access (a common sheet(item:) hack) creates new identity every render and can re-present or flicker. Use `id: \.self` on a wrapper struct or `.absoluteString` as the id.
- iOS 26 SwiftUI `openURL` can request an in-app presentation (`openURL(url, prefersInApp: true)`, or return `.systemAction(prefersInApp: true)` from a custom `OpenURLAction`) which may replace hand-rolled SFSafariViewController wrappers for simple links.
- Universal links to your own domain won't open your app from inside SFSafariViewController in some cases; route internally instead.

## Snippet

```swift
struct SafariView: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> SFSafariViewController {
        let config = SFSafariViewController.Configuration()
        config.entersReaderIfAvailable = false
        return SFSafariViewController(url: url, configuration: config)
    }
    func updateUIViewController(_ vc: SFSafariViewController, context: Context) {}
}

struct LinkRow: View {
    struct Page: Identifiable { let url: URL; var id: String { url.absoluteString } }
    @State private var page: Page?
    let url: URL

    var body: some View {
        Button("Read article") { page = Page(url: url) }
            .fullScreenCover(item: $page) { SafariView(url: $0.url).ignoresSafeArea() }
    }
}
```

## Testing/debugging

- Test non-http input (e.g. "example.com" without scheme, `mailto:`) to confirm validation instead of a crash.
- Test Dynamic Type and Dark Mode with custom tints.
- Web Inspector cannot attach to SFSafariViewController content; reproduce in Safari or a debug `WKWebView` with `isInspectable = true` (iOS 16.4+).
- For OAuth, test cancel (error `.canceledLogin`) and the ephemeral session path.
