# Multiple Windows and Scenes

> If Apple's `app-resizability` skill is installed (Xcode 27: `xcrun agent skills export`), prefer it for making layouts resize (replacing `UIScreen.main`, orientation and idiom checks, asymmetric safe areas) and for migrating an app delegate to scene lifecycle; this file keeps window/scene state, routing, opening and restoring windows, and multi-window rules.

Purpose: let iPad (and Mac Catalyst / visionOS) users run several independent windows of the app, each with its own state.

Min iOS: 13 (UIScene). SwiftUI `openWindow` / `WindowGroup(for:)`: iOS 16. `UISceneSessionActivationRequest`: iOS 17. iPadOS 26 brings a freely resizable windowing system to all iPads (verify details per device). Checked against the iOS 27.2 SDK (Dec 2026).

Apple docs: [UIKit scenes](https://developer.apple.com/documentation/uikit/scenes) · [Transitioning to the scene-based life cycle](https://developer.apple.com/documentation/uikit/transitioning-to-the-uikit-scene-based-life-cycle) · [TN3192: UIRequiresFullScreen](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key) · [HIG: Multitasking](https://developer.apple.com/design/human-interface-guidelines/multitasking)

## Checklist

- [ ] App uses the scene-based lifecycle (SwiftUI `App` or `UIWindowSceneDelegate`); with the iOS 27 SDK an app without scenes fails to launch. App-delegate lifecycle callbacks are deprecated since iOS 26 (migration steps: Apple's `app-resizability`).
- [ ] Info.plist `UIApplicationSceneManifest` > `UIApplicationSupportsMultipleScenes = YES` (SwiftUI templates set it; UIKit apps must add it).
- [ ] Every window gets its own state: navigation path, selection, sign-in context. Use `@SceneStorage` (SwiftUI) or `session.stateRestorationActivity` (UIKit) for per-window restoration.
- [ ] No per-window state in singletons or a global `@Observable` that all windows share by accident. Global settings (theme, accessibility prefs, the data store) are fine to share.
- [ ] Windows are opened with a value (a model ID), never the whole model: `openWindow(value: item.id)` + `WindowGroup(for: Item.ID.self)`.
- [ ] Offer "Open in New Window" in context menus for documents/items, and support dragging an item out to create a window (`.draggable` + matching `NSUserActivity`/`WindowGroup` value; UIKit: `UIWindowScene.ActivationInteraction` or collection view `sceneActivationConfigurationForItemAt`).
- [ ] Each window reacts when its model is deleted or changed elsewhere (close it, show an empty state, or offer restore). Observe via SwiftData/Core Data change notifications or `@Observable` models, not Combine plumbing you don't need.
- [ ] Layout follows the window's size, not idiom, orientation or `UIScreen.main`; with SDK 27 iPhone apps resize too (iPhone Mirroring, on iPad). Supported orientations are only a preference there; declare them on the scene delegate (`supportedInterfaceOrientations(for:)`, iOS 27). How-to: Apple's `app-resizability`.
- [ ] Use `Window(id:)` for single-instance auxiliary windows (e.g. an inspector or "About"), `WindowGroup` for multi-instance, `DocumentGroup` for document apps, `Settings` on macOS.
- [ ] UIKit: list your activity type strings in `NSUserActivityTypes` and put identifiers in `userInfo` (or `targetContentIdentifier`).
- [ ] Route incoming URLs/activities to the right existing window (SwiftUI `.handlesExternalEvents(matching:)`; UIKit `targetContentIdentifier` + `UISceneActivationConditions`).
- [ ] Links, widget taps, quick actions and notification taps all pass through one router that writes into the receiving scene's own navigation state; the route is cleared after it is applied so it can't replay in that window or leak into another.

## Gotchas

- `WindowGroup(for: T.self)` requires `T: Hashable & Codable` because the value is persisted for state restoration. Opening with the same value focuses the existing window instead of creating a duplicate; distinct values create distinct windows.
- `@Environment(\.supportsMultipleWindows)` is false on iPhone; hide "Open in New Window" there rather than showing a dead command.
- `UIApplication.shared.windows` and `keyWindow` on `UIApplication` are deprecated. Find a key window via scenes:
  `UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first { $0.activationState == .foregroundActive }?.keyWindow`. Better: pass the window/scene down instead of searching globally (with several windows there is no single "the" window).
- Presenting alerts/sheets from "the key window" in a multi-window app can land in the wrong window. Present from the view controller or view that triggered the action.
- `openDocument` / `newDocument` environment actions are macOS only.
- Cold-launch connection options (`connectionOptions.userActivities`, `.urlContexts`, `.shortcutItem`) arrive in `scene(_:willConnectTo:options:)` and do NOT also trigger `scene(_:continue:)` / `scene(_:openURLContexts:)`. Handle both paths.
- A scene can be disconnected (memory pressure) while its session survives; `sceneDidDisconnect` is not "window closed". Save state on `sceneDidEnterBackground` / `scenePhase` change.
- Closing a window programmatically: SwiftUI `@Environment(\.dismissWindow)`; UIKit `UIApplication.shared.requestSceneSessionDestruction(_:options:)`.
- Narrow iPad windows (Slide Over, small Stage Manager/iPadOS 26 windows) report compact width. Test the iPhone-style layout on iPad.
- `UIRequiresFullScreen` (TN3192) no longer opts out of resizing with the iOS 27 SDK; the scene resizes discretely instead. Plan for any size and remove the key (see `whats-new-ios27.md` section 1).

## Snippet (SwiftUI)

```swift
@main
struct NotesApp: App {
    @State private var store = NoteStore()

    var body: some Scene {
        WindowGroup { RootView().environment(store) }

        WindowGroup("Note", for: Note.ID.self) { $noteID in
            if let noteID { NoteWindow(noteID: noteID).environment(store) }
        }
        .defaultSize(width: 500, height: 700)
    }
}

struct NoteRow: View {
    let note: Note
    @Environment(\.openWindow) private var openWindow
    @Environment(\.supportsMultipleWindows) private var multiWindow

    var body: some View {
        Text(note.title).contextMenu {
            if multiWindow {
                Button("Open in New Window", systemImage: "macwindow.badge.plus") {
                    openWindow(value: note.id)
                }
            }
        }
    }
}
```

UIKit equivalent of opening a window (iOS 17+):

```swift
let activity = NSUserActivity(activityType: "com.example.note.open") // listed in NSUserActivityTypes
activity.targetContentIdentifier = note.id.uuidString
activity.userInfo = ["noteID": note.id.uuidString]
let request = UISceneSessionActivationRequest(role: .windowApplication, userActivity: activity)
UIApplication.shared.activateSceneSession(for: request) { error in /* log */ }
```

## Testing/debugging

- iPad simulator: test Split View, Slide Over, Stage Manager / iPadOS 26 free-form windows; drag the window edge through compact and regular widths.
- Open three windows on different items, delete one item in another window, confirm each window reacts.
- Kill the app from Xcode with windows open and relaunch: every window should restore its content (state restoration only runs on relaunch from the app switcher state, not after the user swipes the app away).
- Cold launch via URL/activity (`xcrun simctl openurl booted <url>` with the app not running) to exercise the `willConnectTo` path.
- Mac (Designed for iPad / Catalyst) is a quick way to stress multi-window behavior.
