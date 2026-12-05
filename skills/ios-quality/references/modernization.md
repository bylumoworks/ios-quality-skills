# Modernization map: legacy API → current API

> If Apple's `swiftui-specialist` skill is installed (Xcode 27: `xcrun agent skills export`), prefer it for SwiftUI soft-deprecated APIs and when to migrate them; this table keeps its rows because `scripts/legacy-api-scan.sh` maps onto them.
> If Apple's `swiftui-whats-new-27` skill is installed, prefer it for fixing `@State` macro build errors and the iOS 27 toolbar/`AsyncImage` APIs.
> If Apple's `app-resizability` skill is installed, prefer it for replacing `UIScreen.main`, orientation and idiom checks and for moving to scene lifecycle.
> If Apple's `modernize-tests` skill is installed, prefer it for XCTest → Swift Testing conversion.

Checked against the iOS 27.2 SDK (Dec 2026). Use this when writing new code, reviewing code, or adapting an older sample or tutorial snippet. Older material (books, blog posts, Stack Overflow, Apple's own older sample code) often teaches the left column. Prefer the right column unless the deployment target forbids it; when it does, wrap the modern path in `if #available` and keep the legacy path as a fallback.

Apple docs: [SwiftUI](https://developer.apple.com/documentation/swiftui) · [UIKit](https://developer.apple.com/documentation/uikit) · [Scene-based life cycle](https://developer.apple.com/documentation/uikit/transitioning-to-the-uikit-scene-based-life-cycle) · [Xcode 27 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes)

`scripts/legacy-api-scan.sh <path>` finds most left-column patterns automatically.

"Min iOS" is a runtime limit you can gate with `#available`. Anything marked Xcode 26 or 27 / Swift 6.2+ / iOS 26 or 27 SDK is a **compile-time** limit: it fails to build on an older toolchain no matter how it is gated. Confirm the project's Xcode version before using those rows. Rows marked "SDK 27" describe behavior that changes as soon as you *build* with the iOS 27 SDK, whatever the deployment target.

Wording: "deprecated" means the SDK marks it deprecated at a real version; "slated for deprecation" means the header says `deprecated: 100000.0` / `API_TO_BE_DEPRECATED` (replacement exists, no warning yet at a fixed version).

## Contents
Contents · 1. SwiftUI state and data flow · 2. SwiftUI views and modifiers · 3. Navigation and presentation · 4. Concurrency · 5. Accessibility and text · 6. Feedback, empty states, commerce · 7. UIKit · 8. Project, tooling, testing

Open only the section you need (search for its heading).

## Contents
1. SwiftUI state and data flow
2. SwiftUI views and modifiers
3. Navigation and presentation
4. Concurrency
5. Accessibility and text
6. Feedback, empty states, commerce
7. UIKit
8. Project, tooling, testing

---

## 1. SwiftUI state and data flow

| Legacy | Modern | Min iOS | Notes |
|---|---|---|---|
| `class X: ObservableObject` + `@Published` | `@Observable final class X` | 17 | Views re-render only for properties they read. Use `@ObservationIgnored` for non-tracked storage. |
| `@StateObject var x = X()` | `@State private var x = X()` | 17 | With `@Observable` types. |
| `@State var x = 0` **and** `_x = State(initialValue:)` in `init` | Either an initial value on the declaration *or* an assignment in `init`, never both | Xcode 27 (back-deploys to 17) | `@State` is a macro in Xcode 27: the initial value runs once (so `@State private var model = Model()` no longer re-creates the model), and assigning in `init` to a `@State` that also has an initial value keeps the declared value or fails to compile. Drop the initial value and assign only in `init`; write explicit inits instead of the synthesized private memberwise one; don't stack wrappers on `@State`. |
| `@ObservedObject var x` | plain `var x: X` (or `@Bindable var x` when you need `$x.prop`) | 17 | |
| `@EnvironmentObject var x: X` + `.environmentObject(x)` | `@Environment(X.self) private var x` + `.environment(x)` | 17 | Missing value crashes the same way; inject at the root. |
| `.onReceive(timerPublisher)` / Combine pipelines for UI state | `.task { for await … }`, `AsyncStream`, `Observations` (iOS 26+) | 15+ | Keep Combine only where an API only vends publishers. |
| Core Data boilerplate for a new app | SwiftData (`@Model`, `@Query`, `modelContainer`) | 17 | Core Data is still fine for existing stores or advanced needs (e.g. heavy migration control). |
| `@AppStorage` inside a non-View model | `UserDefaults` in the model, or `@AppStorage` in the View/App | — | `@AppStorage` is a DynamicProperty; it is reliable only inside views. |

## 2. SwiftUI views and modifiers

| Legacy | Modern | Min iOS |
|---|---|---|
| `struct X_Previews: PreviewProvider` (+ `.previewDevice` / `.previewLayout` / `.previewDisplayName` / `.previewInterfaceOrientation`) | `#Preview { X() }` (+ `@Previewable @State` for bindings; `#Preview(arguments:)` for grids) | Xcode 15 / 18 for `@Previewable`. `PreviewProvider` and those modifiers are deprecated in Xcode 27 |
| `.textFieldStyle(.roundedBorder)` / `.squareBorder` | `.textFieldStyle(.bordered)` + `.textInputBorderShape(.roundedRectangle / .capsule)` | 27 — old styles slated for future deprecation; keep them when targeting < 27 |
| `.statusBarHidden(_:)` | `.toolbarVisibility(.hidden, for: .statusBar)` (and `.toolbarColorScheme(_:for: .statusBar)`) | 27 — `statusBarHidden` slated for future deprecation |
| `.toolbarMinimizeBehavior(…)` (iOS 26 betas / early samples) | `.toolbarMinimizationBehavior(_:for:)` (`.automatic/.onScrollDown/.onScrollUp/.never`) | 27 — the old name is not in the 27.2 public interface (some sources, including Apple's `swiftui-whats-new-27`, still use it; trust the installed SDK); `tabBarMinimizeBehavior` (26) is unchanged |
| `FileDocument` / `ReferenceFileDocument` | `Document` (`ReadableDocument` + `WritableDocument`) with `URLDocumentConfiguration` and the new `DocumentGroup` inits | 27 — old protocols slated for future deprecation |
| `.foregroundColor(_:)` | `.foregroundStyle(_:)` | 15 |
| `.cornerRadius(_:)` | `.clipShape(.rect(cornerRadius:))` | 17 (shape style syntax) |
| `.edgesIgnoringSafeArea(_:)` | `.ignoresSafeArea(_:edges:)` | 14 |
| `.animation(.default)` (no value) | `.animation(.default, value: x)` or `withAnimation` | 15 |
| `.onChange(of: x) { new in }` | `.onChange(of: x) { old, new in }` or `{ }` | 17 |
| `.onAppear { Task { await load() } }` | `.task { await load() }` / `.task(id:)` | 15 — cancels automatically on disappear |
| `.autocapitalization(_:)` | `.textInputAutocapitalization(_:)` | 15 |
| `.accentColor(_:)` | `.tint(_:)` | 15 |
| `GeometryReader` just to read size | `.onGeometryChange(for:of:action:)`, `containerRelativeFrame`, `ViewThatFits`, custom `Layout` | 16–18 |
| `ScrollViewReader` for simple positioning | `.scrollPosition(id:)`, `.scrollTargetBehavior`, `.defaultScrollAnchor` | 17 |
| `matchedGeometryEffect` hero to a pushed screen | `.matchedTransitionSource` + `.navigationTransition(.zoom(...))` | 18 |
| Hand-rolled glass/blur bars | System bars + `.glassEffect()` / `GlassEffectContainer` for custom controls (Liquid Glass) | 26 |

## 3. Navigation and presentation

| Legacy | Modern | Min iOS |
|---|---|---|
| `NavigationView` | `NavigationStack` (+ `NavigationPath`) or `NavigationSplitView` | 16 |
| `NavigationLink(destination:)` | `NavigationLink(value:)` + `.navigationDestination(for:)` | 16 |
| `.navigationBarItems(...)` | `.toolbar { ToolbarItem(placement: …) }` | 14 |
| Ad-hoc Done/Cancel placement | `.confirmationAction` / `.cancellationAction` placements | 14 |
| Custom half-sheet controllers | `.presentationDetents([.medium, .large])`, `.presentationBackgroundInteraction` | 16 / 16.4 |
| `.actionSheet` / `Alert(...)` structs | `.confirmationDialog` / `.alert(_:isPresented:actions:message:)` | 15 |
| `UIApplication.shared.windows.first` / `keyWindow` | scene-based: `(UIApplication.shared.connectedScenes.first as? UIWindowScene)?.keyWindow`, or pass the scene/window explicitly | 15 |
| App-delegate-only lifecycle | Scene lifecycle (`UISceneDelegate` or SwiftUI `App`). **Required when building with SDK 27**: a non-scene app built with it fails to launch | 13+ (SDK 27) |
| `UIApplicationDelegate` lifecycle callbacks (`applicationDidBecomeActive`, `applicationWillResignActive`, `applicationDidEnterBackground`, …) | `UISceneDelegate` equivalents (`sceneDidBecomeActive(_:)` …) or the `UIApplication` notifications | deprecated iOS 26 |
| App delegate `application(_:supportedInterfaceOrientationsFor:)` | `UIWindowSceneDelegate.supportedInterfaceOrientations(for:)` | deprecated iOS 27; orientation is only a preference in resizable environments |

## 4. Concurrency

| Legacy | Modern | Notes |
|---|---|---|
| `DispatchQueue.main.async { }` for UI | `@MainActor` types/functions, `await MainActor.run { }` | Swift 6 strict concurrency flags the old pattern in many places. |
| `DispatchQueue.global().async` for work | `Task { }` / `Task.detached` / `async let` / task groups; actors for shared mutable state | |
| `asyncAfter` delays in UI | `try await Task.sleep(for: .seconds(n))` inside `.task` | Cancellation comes free. |
| Completion-handler APIs | the `async` overload (most Apple APIs have one) or `withCheckedThrowingContinuation` | |
| `NotificationCenter.addObserver` + selector | `for await _ in NotificationCenter.default.notifications(named:)` | Inside `.task`. |
| Combine `Timer.publish` | `.task { while !Task.isCancelled { …; try? await Task.sleep(…) } }` or `TimelineView` for display | |
| Swift 5 language mode in new targets | Swift 6 language mode; fix `Sendable` warnings rather than suppressing | |

## 5. Accessibility and text

| Legacy | Modern | Min iOS |
|---|---|---|
| `.accessibility(label:)`, `.accessibility(hint:)`, `.accessibility(addTraits:)`, `.accessibility(hidden:)` | `.accessibilityLabel`, `.accessibilityHint`, `.accessibilityAddTraits`, `.accessibilityHidden` | 14 |
| `@Environment(\.sizeCategory)` / `ContentSizeCategory` | `@Environment(\.dynamicTypeSize)` / `DynamicTypeSize`, `.dynamicTypeSize(...range)` | 15 |
| `UIAccessibility.post(notification: .announcement, …)` from SwiftUI | `AccessibilityNotification.Announcement("…").post()` | 17 |
| Manual VoiceOver focus hacks | `@AccessibilityFocusState` + `.accessibilityFocused` | 15 |
| Manual accessibility test passes only | add `XCUIApplication().performAccessibilityAudit()` to UI tests | 17 |
| `.font(.system(size: 17))` | text styles (`.body`, `.headline`…) or `.custom(_:size:relativeTo:)` | — |
| `NSLocalizedString` + `.strings` files | String Catalogs (`.xcstrings`), `String(localized:)`, `LocalizedStringResource` | Xcode 15 |
| `.stringsdict` plurals | plural variants in the String Catalog; `^[\(n) item](inflect: true)` for automatic grammar agreement | Xcode 15 / iOS 15 |
| `DateFormatter`/`NumberFormatter` instances | `date.formatted(...)`, `value.formatted(.currency(code:))`, `Text(date, style:)` | 15 |

## 6. Feedback, empty states, commerce

| Legacy | Modern | Min iOS |
|---|---|---|
| `UIImpactFeedbackGenerator` from SwiftUI | `.sensoryFeedback(.success, trigger: x)` | 17 |
| Custom empty-state views | `ContentUnavailableView` (incl. `.search`) / `UIContentUnavailableConfiguration` | 17 |
| Custom spinner for SF Symbols | `.symbolEffect(.pulse / .bounce / .variableColor …)`, `.contentTransition(.symbolEffect(.replace))` | 17 |
| Hand-built paywall + StoreKit 1 | StoreKit 2 (`Product`, `Transaction.updates`), `SubscriptionStoreView` / `StoreView` / `ProductView` | 15 / 17 |
| `SKStoreReviewController.requestReview()` | `@Environment(\.requestReview)` | 16 |
| Custom "manage subscription" UI | `.manageSubscriptionsSheet(isPresented:)`, `.offerCodeRedemption(isPresented:)` (iOS 16) | 15+ |
| `.offerCodeRedemption(isPresented:onCompletion:)` returning `Result<Void, Error>` | `.offerCodeRedemption(options:isPresented:onCompletion:)`, whose result carries a `VerificationResult<Transaction>`; handle it directly instead of waiting only on `Transaction.updates` | 27 (old form deprecated iOS 27) |
| Refund via URL | `Transaction.beginRefundRequest(in: windowScene)` / `.refundRequestSheet` | 15 |
| `UIActivityItemSource` for every share | `Transferable` + `ShareLink` (SwiftUI); keep item sources for UIKit metadata needs | 16 |
| SiriKit intent definition files | App Intents (`AppIntent`, `AppShortcutsProvider`, `AppEntity`) | 16 |
| `static var openAppWhenRun = true` on an intent | `static var supportedModes` | 26 (`openAppWhenRun` deprecated iOS 26) |
| `CLGeocoder` / `MKPlacemark` | MapKit `MKGeocodingRequest` / `MKReverseGeocodingRequest`, `MKMapItem` `location` / `address` / `addressRepresentations` | 26 (both deprecated iOS 26) |
| `TimelineProvider` with completion handlers only | `AppIntentTimelineProvider` (configurable) and async timeline methods; `.containerBackground(for: .widget)` required | 17 |

## 7. UIKit

| Legacy | Modern | Min iOS |
|---|---|---|
| `traitCollectionDidChange(_:)` | `registerForTraitChanges(_:handler:)` | 17 |
| `UIButton` `imageEdgeInsets` / `titleEdgeInsets` | `UIButton.Configuration` | 15 |
| `cellForRowAt` + `reloadData()` | diffable data source + cell registrations + content configurations; `reconfigureItems` over `reloadItems` | 13 / 14 / 15 |
| `UIGraphicsBeginImageContext` | `UIGraphicsImageRenderer` | 10 |
| `UIImage(named:)` then resize on main thread | `preparingThumbnail(of:)` / `byPreparingForDisplay()` (async variants) | 15 |
| `UISplitViewController` master/detail vocabulary | column-style init (`style: .doubleColumn/.tripleColumn`) | 14 |
| `UIMenuController` | `UIEditMenuInteraction` | 16 |
| Long-press for previews (3D Touch era peek/pop) | `UIContextMenuConfiguration` with preview provider | 13 |
| `UIPencilInteraction` tap only | also handle squeeze / hover where relevant (Pencil Pro) | 17.5 |
| Status bar via `UIApplication.shared.statusBarStyle` | per-VC `preferredStatusBarStyle` + `setNeedsStatusBarAppearanceUpdate()` | 9 |
| `navigationItem.barMinimizeBehavior` / `barMinimizationSafeAreaAdjustment` (iOS 26 betas / early samples) | `navigationItem.navigationBarMinimization` (`UIBarMinimization`) | 27 — old names not in the 27.2 headers |
| `if UIApplication.shared.canOpenURL(url) { open(url) }` | Call `open(_:options:completionHandler:)` and handle `false`; prefer universal links | deprecated iOS 27 |
| `UIScreen.main.displayLink(withTarget:selector:)` | `windowScene.displayLink(target:selector:)` | 27 (old deprecated iOS 27) |
| `UIScreen.main` bounds / idiom / orientation to choose a layout | size classes, container size, `windowScene.effectiveGeometry` | iPhone apps are resizable on SDK 27 (iPhone Mirroring, on iPad) |
| UIView relying on default 8 pt layout margins | set margins explicitly or `preservesSuperviewLayoutMargins = true` | default margins are zero on iOS 27.1+ |

## 8. Project, tooling, testing

| Legacy | Modern | Notes |
|---|---|---|
| XCTest for unit tests only | Swift Testing (`import Testing`, `@Test`, `#expect`) for new unit tests; XCTest still for UI tests and performance | Xcode 16 |
| No privacy manifest | `PrivacyInfo.xcprivacy` with required-reason API declarations (e.g. `UserDefaults`, file timestamps, system boot time) | Required for App Store submissions; verify the current list of required-reason APIs |
| Hard-coded launch screens via storyboard | `UILaunchScreen` Info.plist dictionary | iOS 14. With SDK 27 a launch screen key (`UILaunchScreen`, `UILaunchScreens`, `UILaunchStoryboardName` or `UILaunchStoryboards`) is required; App Store rejects builds without one |
| On-Demand Resources (`NSBundleResourceRequest`, tags) | Background Assets (managed asset packs) | ODR deprecated iOS 27 |
| `UIDesignRequiresCompatibility = YES` to postpone Liquid Glass | Remove it and fix the UI | ignored when building with SDK 27 |
| `UIRequiresFullScreen = YES` to opt out of resizing | Support any size; drop the key (TN3192) | with SDK 27 the key only yields discrete resizing |
| Separate per-size app icons | single 1024 pt icon (Xcode 14+); iOS 26 layered icons via Icon Composer (bundled with Xcode) | |
| `print` debugging | `Logger` (`os`) with categories and privacy annotations | 14 |
| Manual launch-time measurement | XCTest `XCTApplicationLaunchMetric`, Xcode Organizer, MetricKit | |
| `MXMetricManager.shared` + `MXMetricManagerSubscriber` | `MetricManager()` (Swift; iterate its `metricReports` / `diagnosticReports` async sequences) | 27; `MXMetricManager` slated for future deprecation. Recompile with SDK 27: `HitchTimeMetric.ratio` type changed and `scrollHitchTime` was removed from the Swift API |
