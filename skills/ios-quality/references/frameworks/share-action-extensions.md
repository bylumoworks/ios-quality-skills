# Share and Action Extensions

Purpose: let users send content into the app (Share) or transform content in place (Action) from any share sheet.

Min iOS: 8. Async `NSItemProvider` loading and `UTType`: 14+/15+. SwiftUI hosting in extensions: 13+.

Apple docs: [NSItemProvider](https://developer.apple.com/documentation/foundation/nsitemprovider) · [Uniform Type Identifiers](https://developer.apple.com/documentation/uniformtypeidentifiers) · [HIG: Activity views](https://developer.apple.com/design/human-interface-guidelines/activity-views)

Share vs Action: Share extensions appear in the top row with the full-color app icon and usually post/save content elsewhere; Action extensions appear in the action list with a template (monochrome) icon and usually return modified content to the host. Technically they can do nearly the same things.

## Checklist

- [ ] At most one Share extension per app (multiple Action extensions are allowed). When updating an existing one, add capabilities rather than changing its core behavior.
- [ ] `NSExtensionActivationRule` is a specific dictionary (e.g. `NSExtensionActivationSupportsImageWithMaxCount = 10`, `NSExtensionActivationSupportsWebURLWithMaxCount = 1`, `NSExtensionActivationSupportsText = YES`, `NSExtensionActivationSupportsFileWithMaxCount`, `NSExtensionActivationSupportsMovieWithMaxCount`) or a precise `SUBQUERY` predicate over UTIs. Never ship `TRUEPREDICATE` (Xcode warns; App Review rejects).
- [ ] Skip storyboards: delete `NSExtensionMainStoryboard`, set `NSExtensionPrincipalClass` to `$(PRODUCT_MODULE_NAME).ShareViewController`.
- [ ] Use a plain `UIViewController` hosting SwiftUI via `UIHostingController` as a child; avoid the dated `SLComposeServiceViewController` template.
- [ ] Read input from `extensionContext?.inputItems as? [NSExtensionItem]` > `attachments` (`NSItemProvider`); check `hasItemConformingToTypeIdentifier(UTType.x.identifier)` before loading.
- [ ] Always finish: `completeRequest(returningItems:)` (Share: `[]`; Action: the transformed `NSExtensionItem`s) or `cancelRequest(withError:)`. Pass completion/cancel callbacks into the SwiftUI view.
- [ ] Share data with the app through an App Group (`UserDefaults(suiteName:)`, shared container files, shared SwiftData/Core Data store) and shared code in a Swift package/framework.
- [ ] Keychain sharing group if the extension needs auth tokens.
- [ ] Downsample images (`CGImageSourceCreateThumbnailAtIndex`) instead of loading full-resolution `UIImage`s.
- [ ] Hand long work (uploads) to a background `URLSession` with a shared-container identifier (`sharedContainerIdentifier`) so it survives the extension closing.
- [ ] Teach discovery (TipKit or onboarding): users may need to enable/reorder the extension in the share sheet's "Edit Actions".
- [ ] Extension's deployment target and version/build numbers match the app (mismatches warn at upload).

## Gotchas

- Extensions run in a separate, short-lived process with no `UIApplication.shared` (APIs marked `NS_EXTENSION_UNAVAILABLE` won't compile with "Require Only App-Extension-Safe API"), no long-running background tasks, and restricted access (e.g. no microphone recording; some HealthKit/EventKit UI unavailable).
- Memory limits are undocumented and vary by device/OS; the book cites ~10-15 MB, other reports are much higher. Treat it as tight: jetsam kills the extension without a crash log in your code.
- A Share extension cannot directly open its containing app (`openURL` is unavailable). Don't rely on responder-chain hacks; finish the request and let the app pick up data from the App Group next launch.
- The host app decides what it provides: Safari can give a URL, a web page (via `NSExtensionJavaScriptPreprocessingFile`), or both. Photos gives file URLs or images. Test with several hosts.
- `loadItem` may return `URL`, `Data`, `UIImage`, or `String` depending on the host; handle all forms for a type.
- iOS 27 SDK deprecates the type-identifier `NSItemProvider` calls (`loadItem(forTypeIdentifier:options:)`, `registerItem(forTypeIdentifier:loadHandler:)`) in favor of class-based loading (`loadObject(ofClass:)`, `registerObject(ofClass:visibility:loadHandler:)`) or `loadTransferable(type:)`. The snippet below still uses `loadItem` because it works on every supported version; expect a deprecation warning when building with SDK 27 and prefer the object/Transferable APIs in new code.
- `NSItemProvider` callbacks arrive on arbitrary queues. Hop to the main actor before UI updates; with Swift 6, wrap non-Sendable results carefully.
- App Group container writes from the extension aren't observed live by the app; reload on `scenePhase == .active` or use Darwin notifications.

## Snippet

```swift
import UIKit
import SwiftUI
import UniformTypeIdentifiers
import CoreTransferable   // needed for NSItemProvider.loadTransferable

final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let root = ShareView(onSave: { [weak self] in self?.save($0) },
                             onCancel: { [weak self] in
                                 self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
                             })
        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(host.view)
        host.didMove(toParent: self)

        Task { await loadSharedURL() }
    }

    private func loadSharedURL() async {
        let providers = (extensionContext?.inputItems as? [NSExtensionItem])?
            .flatMap { $0.attachments ?? [] } ?? []
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.url.identifier) }),
              let url = try? await withCheckedThrowingContinuation({ (c: CheckedContinuation<URL, any Error>) in
                  _ = provider.loadTransferable(type: URL.self) { c.resume(with: $0) }   // iOS 16+; loadItem(forTypeIdentifier:) is deprecated in iOS 27
              })
        else { return }
        // update view model with url
    }

    private func save(_ item: SharedItem) {
        SharedStore(appGroup: "group.com.example.app").append(item)
        extensionContext?.completeRequest(returningItems: [])
    }
}
```

## Testing/debugging

- Select the extension scheme, Run, and pick a host app (Safari, Photos, Notes). Breakpoints work in the extension process.
- If breakpoints don't hit: Debug > Attach to Process by PID or Name (extension name) and trigger the share sheet.
- Verify activation rules by sharing many types (1 image, 20 images, a PDF, text, a URL) and confirm the extension only appears when it should.
- Watch memory in Xcode's debug gauge while sharing large photos/videos.
- Console.app filtered by the extension's process name for crashes/jetsam.
