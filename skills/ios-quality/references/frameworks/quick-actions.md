# Home Screen Quick Actions

Purpose: long-press the app icon to jump straight to a common task (new item, search, last document).

Min iOS: 9 (introduced with 3D Touch; the book's "iOS 12" is wrong). Available via long-press on all devices since iOS 13. SF Symbol icons (`UIApplicationShortcutIconSymbolName` / `init(systemImageName:)`): 13.

Apple docs: [UIApplicationShortcutItem](https://developer.apple.com/documentation/uikit/uiapplicationshortcutitem) · [HIG: Home Screen quick actions](https://developer.apple.com/design/human-interface-guidelines/home-screen-quick-actions)

## Checklist

- [ ] Up to 4 app-defined items total (static + dynamic); the system adds its own (Edit Home Screen, Share App, Remove App).
- [ ] Static items in Info.plist `UIApplicationShortcutItems` (each: `UIApplicationShortcutItemType`, `UIApplicationShortcutItemTitle`, optional `UIApplicationShortcutItemSubtitle`, `UIApplicationShortcutItemIconSymbolName` or `UIApplicationShortcutItemIconType`, `UIApplicationShortcutItemUserInfo`). Static items appear right after install.
- [ ] Dynamic items via `UIApplication.shared.shortcutItems = [...]` (e.g. recent documents); they appear only after the app has run once. Supplying more than fit is safe; extras are dropped.
- [ ] Item `type` strings are constants (an enum with raw values), ideally reverse-DNS.
- [ ] Short, predictable, verb-first titles; subtitles only when they add needed context (e.g. the document name). Localize titles (static ones via `InfoPlist.xcstrings`).
- [ ] Handle cold launch: read `connectionOptions.shortcutItem` in `scene(_:willConnectTo:options:)`, stash it, act once UI is ready (`sceneDidBecomeActive`).
- [ ] Handle warm launch: `windowScene(_:performActionFor:completionHandler:)` and always call the completion handler with whether you handled it.
- [ ] Guard edge cases: action needs sign-in, referenced item was deleted, app mid-onboarding. Fall back gracefully, never crash.
- [ ] Refresh dynamic items when the underlying data changes (and clear them on sign-out).

## Gotchas

- SwiftUI has no first-party quick-action modifier (still none in the iOS 27 SDK). Use `@UIApplicationDelegateAdaptor`, return a `UISceneConfiguration` from `application(_:configurationForConnecting:options:)` with `delegateClass = QuickActionSceneDelegate.self`, and forward actions into an `@Observable` router in the environment. Read the shortcut from `options.shortcutItem` there too for cold launch.
- With a scene delegate in place, the app-delegate `application(_:performActionFor:)` is not called; only the scene delegate one is.
- If you act in `willConnectTo` before the root view exists, navigation is lost. Defer until the scene is active or route through state the root view reads on appear.
- `userInfo` values must be property-list types (`NSSecureCoding`); store IDs, not objects.
- Dynamic shortcut items persist across launches and updates; stale items pointing at deleted content must be refreshed or handled.
- Debugging launch-time handling requires attaching before launch (see below); running from Xcode starts the app normally and never sees the shortcut.

## Snippet

```swift
enum QuickAction: String { case newEntry = "com.example.app.newEntry", search = "com.example.app.search" }

@Observable final class QuickActionRouter { var pending: QuickAction? }

final class AppDelegate: NSObject, UIApplicationDelegate {
    let router = QuickActionRouter()
    func application(_ app: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        if let item = options.shortcutItem { router.pending = QuickAction(rawValue: item.type) }
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = QuickActionSceneDelegate.self
        return config
    }
}

final class QuickActionSceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene, performActionFor item: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        let delegate = UIApplication.shared.delegate as? AppDelegate
        let action = QuickAction(rawValue: item.type)
        delegate?.router.pending = action
        completionHandler(action != nil)
    }
}

// In the root view: .onChange(of: router.pending, initial: true) { _, action in handle(action) }
```

Dynamic items:

```swift
UIApplication.shared.shortcutItems = recentDocs.prefix(2).map {
    UIApplicationShortcutItem(type: "com.example.app.openDoc", localizedTitle: $0.title,
                              localizedSubtitle: nil, icon: UIApplicationShortcutIcon(systemImageName: "doc"),
                              userInfo: ["id": $0.id.uuidString as NSString])
}
```

## Testing/debugging

- Cold launch: Edit Scheme > Run > Info > Launch: "Wait for the executable to be launched", Run, then long-press the icon in the simulator and choose the action; breakpoints in `willConnectTo` / `configurationForConnecting` will hit.
- Warm launch: background the app, use the action, confirm completion handler is called.
- Test with the user signed out and with the target content deleted.
