# What's new for app developers: iOS 27, Xcode 27, Swift 6.3 / 6.4

> If Apple's `swiftui-whats-new-27` skill is installed (Xcode 27: `xcrun agent skills export`), prefer it for the SwiftUI 27 APIs it covers (`@State` macro, `@ContentBuilder`, toolbar, reordering, swipe actions, `AsyncImage`, item-binding alerts); this file keeps build breakers, other SwiftUI changes, and all non-SwiftUI, non-App Intents topics.
> If Apple's `app-intents-whats-new-27` skill is installed, prefer it for iOS 26/27 App Intents APIs; this file keeps SiriKit deprecations, Foundation Models and Core AI.
> If Apple's `building-document-based-swiftui-applications` skill is installed, prefer it for the `Document` protocols and `DocumentGroup`; this file keeps the deprecation status.
> If Apple's `app-resizability` skill is installed, prefer it for removing `UIScreen.main`/orientation/idiom checks and scene-lifecycle migration; this file keeps the SDK 27 facts that force that work.

Checked December 2026 against Xcode 27.2 (27B52), the iOS 27.2 SDK and Swift 6.4.2. Sources: the iOS & iPadOS 27 / 27.2
release notes, the Xcode 27 / 27.2 release notes, swift.org release posts, WWDC26 session pages, and `grep` of the SDK's
`.swiftinterface` files and headers. Items marked **verify** were reported by a WWDC page or a secondary source but could
not be confirmed in the SDK or in Apple's release notes.

Key: **SDK** means the behavior applies when you *build* with the iOS 27 SDK, whatever the deployment target.
`anyAppleOS 27` is the new single-version availability spelling (Swift 6.4); for iOS it means iOS 27.

Release notes: [iOS 27](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes) ·
[iOS 27.2](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27_2-release-notes) ·
[Xcode 27](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes) ·
[Xcode 27.2](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes)

---

## Contents
1. Hard requirements and build breakers (read first) · 2. SwiftUI · 3. UIKit · 4. Liquid Glass and design · 5. Accessibility · 6. App Intents, Siri, Apple Intelligence, Foundation Models · 7. WidgetKit, Live Activities, Controls · 8. StoreKit · 9. Other frameworks and deprecations · 10. Swift 6.3 (Mar 2026) and 6.4 (Sep 2026, ships in Xcode 27) · 11. Xcode 27 tooling · Changed since iOS 26 (advice that is now wrong)

Open only the section you need (search for its heading).

## 1. Hard requirements and build breakers (read first)

| Item | Applies | What to do |
|---|---|---|
| **UIScene lifecycle is mandatory.** Apps built with the latest SDK that don't use scenes fail to launch. | SDK 27 | Adopt `UISceneDelegate` (or SwiftUI `App`). [Transitioning to the scene-based life cycle](https://developer.apple.com/documentation/uikit/transitioning-to-the-uikit-scene-based-life-cycle) |
| **Launch screen required.** Info.plist must have `UILaunchScreen`, `UILaunchScreens`, `UILaunchStoryboardName` or `UILaunchStoryboards`; App Store rejects builds without one. | SDK 27 | Add a `UILaunchScreen` dict. See TN3208. |
| **`UIDesignRequiresCompatibility` ignored.** The Liquid Glass opt-out key from iOS 26 does nothing when you build for iOS 27+. | SDK 27 | Remove it; fix the UI instead. [Key docs](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility) |
| **`UIRequiresFullScreen` no longer opts out of resizing** on iPhone or iPad; with the key set the scene resizes *discretely* (snaps to a matching screen size). `UIRequiresFullScreenIgnoredStartingWithVersion` controls the cut-over. | SDK 27 | Support any size; drop the key. [TN3192](https://developer.apple.com/documentation/technotes/tn3192-migrating-your-app-from-the-deprecated-uirequiresfullscreen-key) |
| **iPhone apps are resizable** in iPhone Mirroring on Mac and when run on iPad (still phone idiom). Supported orientations become a preference that resizable environments ignore; Mirroring always reports portrait. | iOS 27 | Lay out from size classes / container size, not idiom, orientation or `UIScreen.main`. WWDC26 278 "Modernize your UIKit app" |
| **`TabView` selection must be a visible tab**; selecting a hidden/unavailable tab may crash. | SDK 27 | Clamp selection when tabs are hidden. |
| **`@State` is now a macro** (back-deploys to iOS 17). Initial-value expressions run once. Views that compiled before can fail ("used before being initialized", "invalid redeclaration of synthesized property", missing private memberwise init), and assigning in `init` to a `@State` that also has an initial value silently keeps the declared value. | Xcode 27 | Give an initial value *or* assign in `init`, never both; write explicit inits; don't stack other wrappers on `@State`. Details: Apple's `swiftui-whats-new-27`. |
| **MetricKit type change**: `HitchTimeMetric.ratio` now uses `HitchTimeRatio`; `ScrollHitchTimeMetric` / `scrollHitchTime(_:)` removed from the Swift API. Old binaries can crash at launch. | SDK 27 | Recompile; use `HitchTimeMetric`. |
| **Swift dependency scanner** errors if two visible module maps declare the same Clang module name. | Xcode 27 | De-duplicate vendored `module.modulemap` files. |
| **ld64 removed** (`-ld_classic` unsupported). Xcode 27 runs only on Apple silicon, needs macOS Tahoe 26.6+. | Xcode 27 | Remove `-ld_classic` from linker flags. |
| **IB `toolchain` compile mode** is default for UIKit storyboards/xibs (no simulator needed). | Xcode 27 | If output differs, `IBC_COCOATOUCH_COMPILER_MODE = simulator`. |
| **UIView default layout margins are zero** on iOS 27.1+. A VC still gives its root view `systemMinimumLayoutMargins`. | iOS 27.1 | Set `preservesSuperviewLayoutMargins = true` on subviews that relied on default 8 pt margins. |

**App Store submission rules (as of Dec 2026)**: since 28 Apr 2026 uploads must use Xcode 26+ and an iOS 26 SDK; since
9 Sep 2026 iOS apps must target iOS 13 or later. Apple has not yet posted the date when the iOS 27 SDK becomes the minimum
(previous years used late April). **verify** on [Upcoming Requirements](https://developer.apple.com/news/upcoming-requirements/).
ATT (27.2): the EU now gets an expanded prompt and yearly reprompting; the expanded prompt is mandatory in France, Germany, Italy,
Poland and Romania: `requestTrackingAuthorization(preferExpandedInterface:…)`.

## 2. SwiftUI

New in 27 with detail in Apple's `swiftui-whats-new-27`: `reorderable()` + `reorderContainer(for:)`, `swipeActionsContainer()`, toolbar `visibilityPriority` / `ToolbarOverflowMenu`, item-binding `alert` / `confirmationDialog`, `AsyncImage(request:)`. Without that skill, read the SDK interface. What changes behavior or builds:

- **Name check:** bar minimization is `toolbarMinimizationBehavior(_:for:)` in the 27.2 public SwiftUI interface (plus `toolbarMinimizationSafeAreaAdjustment` / `toolbarMinimizationRestoration`); `toolbarMinimizeBehavior` is not in it. If a source (Apple's skill included) uses the other spelling and it doesn't compile, trust the installed SDK. `tabBarMinimizeBehavior` (iOS 26) still exists.
- `ContentBuilder` is a typealias of `ViewBuilder`, but the unified builders can make `overlay`/`background` `ShapeStyle` calls and shadowed type names ambiguous after the SDK update; fix per Apple's skill or by spelling the type.
- `AsyncImage` HTTP-caches by default; drop home-made caches for simple cases.
- `textSelection(.enabled)` on `Text` now uses full system selection; custom gestures on selectable `Text` may need `.highPriorityGesture`.
- Menu-item symbol images are hidden by default (iPad menu bar, macOS context menus); use `.labelStyle(.titleAndIcon)` where the icon names an object.
- `@Entry` warns for class instances/closures as defaults; use value types or optionals.
- Documents: `Document` / `ReadableDocument` / `WritableDocument` (+ `DocumentReader` / `DocumentWriter`) are new; `FileDocument` / `ReferenceFileDocument` are slated for future deprecation (`deprecated: 100000`), not deprecated yet.
- Soft-deprecated in 27: `.roundedBorder`/`.squareBorder` text fields and `statusBarHidden(_:)` (see "Changed since iOS 26", item 8).

Other iOS 27 SwiftUI APIs (not in Apple's what's-new skill; check the SDK before use):

| API | Avail. | What to do |
|---|---|---|
| `axisBehavior(_:)`, `toolbarVerticalBehavior`, `toolbarVerticalCompressionBehavior`, `EnvironmentValues.toolbarVerticalEdge` | iOS 27 | Bars can be vertical (iPhone Duo / wide layouts). Don't assume a top nav bar. |
| `defaultTabBarPlacement(_:)` (`.tabBar/.sidebar`), `isTabViewSidebarAvailable`, `defaultSectionExpansion` | iOS 27 | iPhone apps may opt into a sidebar; check availability first. |
| `TabsPickerStyle` (`.pickerStyle(.tabs)`) | iOS 27 | For pickers that switch views; VoiceOver says "tabs". Keep `.segmented` for value choices. |
| `LabeledContent` inside `Menu` → item subtitle | SDK 27 | Secondary text in menu rows. |
| `GeometryProxy.concentricCornerRadii`, `concentricCornerRadii(in:)` | iOS 27 | Match custom drawing to container corners. |
| `presentationPlacement(_:)` (`.leading/.center/.trailing`) | iOS 27 | Position sheets on wide layouts. |
| `ArrangementView` (`.split` / `.overlay`), `splitArrangementLayoutRatio`, `overlayArrangementEdge` | iOS 27 | Adaptive two-pane layouts. **verify** usage in docs. |
| `onHingeChange`, `DeviceHinge`, `reservedRegions(kind:)` (`.occlusion/.division`) | iOS 27.1 | iPhone Duo: keep content out of the hinge region. |
| `sceneAccessory` + `ExternalNonInteractiveAccessory`, `CameraCaptureAccessory` | iOS 27 | External non-interactive displays are no longer offered automatically. |
| `copyable`, `cuttable`, `pasteDestination(for:)` with `Transferable` | iOS 27 | Copy/paste without `NSItemProvider`. |
| `task(name:executorPreference:priority:)` | iOS 27 | Named tasks show in Instruments' Swift Task tracks. |
| Lazy stacks "prefetch" subviews | iOS 27 | WWDC26 claim; no public API found. **verify** |

## 3. UIKit

| API | Avail. | What to do |
|---|---|---|
| `UINavigationItem.navigationBarMinimization` (`UIBarMinimization`, `.onScrollDown/.onScrollUp/.never`) | iOS 27 | New in 27 (`barMinimizeBehavior` appears only in pre-release material; it is not in the 27.2 SDK headers). |
| `UIBarButtonItem.visibilityPriority`, `axisBehavior` | iOS 27 | Same as SwiftUI priority: decide what stays visible. |
| `UITabBarController.prominentTabIdentifier`, `sidebar.preferredPlacement`, `sidebar.isAvailable`, `performBatchUpdates` | iOS 27 | Keep a key tab visible when the bar collapses; iPhone sidebar opt-in. |
| `UIMenuElement.preferredImageVisibility` | iPadOS 27 | Menu images hidden by default in the menu bar; opt in per element. |
| `UIWindowScene.displayLink(target:selector:)`, `UIWindowSceneDelegate.supportedInterfaceOrientations(for:)` | iOS 27 | Replace `UIScreen.displayLink…` and app-delegate orientation methods (deprecated). |
| `UIApplication.canOpenURL(_:)` deprecated | iOS 27 | Call `open(_:)` and handle the failure; prefer universal links. |
| `UIScene.extendStateRestoration` / `completeStateRestoration` | iOS 27 | Extend restoration across background → foreground transitions. |
| `UISheetPresentationController.preferredPlacement` | iOS 27 | Leading/center/trailing sheet placement. |
| `UIHingeInteraction`, `UIHinge`, `UIView.reservedRegions(ofKind:)`, `UITraitCollection.verticalBarEdge` | iOS 27.1 (verify `verticalBarEdge`) | iPhone Duo / vertical-bar layouts. |
| `UIArrangementViewController` (`UISplitArrangement`, `UIOverlayArrangement`) | iOS 27 | UIKit counterpart of `ArrangementView`. **verify** |
| `systemPrefersReducedResourceUsage` trait + `UIApplication` notification | iOS 27 | Lower frame rates/effects when set. |
| `UIDragInteraction` may start without a user gesture (Siri reads drag content) | iOS 27 | No animations/modal UI in `sessionWillBegin`; do it in `sessionDidMove`. |
| Presented VC traits come from the superview chain, not the presentation controller | SDK 27 | Recheck custom `UIPresentationController` trait overrides. |
| `UISearchController` centered placement puts the scope bar inline | SDK 27 | Recheck search bar layouts. |
| Trackpad/mouse scroll, pinch and rotate now reach UIKit (`UIEvent.EventType.scroll` / `.transform`) on device and Simulator | Xcode 27 | Expect pointer effects while testing. |
| `NSTextTable` available to UIKit; `UITextView` grammar-check type | iOS 27 | — |

## 4. Liquid Glass and design

- No new public glass API in iOS 27: `Glass` still has `.regular/.clear/.identity` with `.tint` and `.interactive`; `UIGlassEffect` is unchanged. Refreshed system materials, bars and typography come from recompiling.
- Users get a system control for glass opacity (clear ↔ opaque). Never hard-code a background that assumes clear glass; test with Reduce Transparency and Increase Contrast. (control: secondary sources, **verify** the name)
- The `.automatic` scroll-edge effect looks different; re-check any forced `.soft`/`.hard` overrides (WWDC26 278).
- Icon Composer 2.0 adds a sharper rendering mode for the 2027 OSes (refraction, outer specular, deeper shadows). Preview icons in both design generations.
- Menu symbol images are hidden by default in menu bars (see SwiftUI/UIKit above). Check the updated HIG.

## 5. Accessibility

| API | Avail. | What to do |
|---|---|---|
| `XCUIDevice.voiceOverService` (`XCUIVoiceOverService`: `enable()`, `moveForward()`, `moveIn()`, `currentSpeech()` …) | Xcode 27 | Drive VoiceOver from UI tests and assert spoken output and order. |
| `AccessibilityAttributes.accessibilitySpeechSSML` | iOS 27 | SSML pronunciation inside `AttributedString`. |
| `AccessibilitySettings.applicationAccessibilityEnabledDidChange` message | iOS 27 | Observe with `NotificationCenter` messages instead of polling. |
| `AccessibilitySettings.showBordersEnabled`, `prefersActionSliderAlternative` | iOS 26.1 | Respect "Show Borders"; Previews can now override Control Borders and Increase Contrast. |
| `TabsPickerStyle` | iOS 27 | Correct "tabs" trait for tab-like pickers. |
| `reorderable` drag reordering | iOS 27 | Not automatically VoiceOver-friendly; add move actions. |

## 6. App Intents, Siri, Apple Intelligence, Foundation Models

App Intents API detail for iOS 26/27 (App Schema domains incl. `.system.searchInApp`, on-screen entity annotation, `IndexedEntity`, `OwnershipProvidingEntity` / `SyncableEntity`, `CancellableIntent` / `LongRunningIntent`, `AppUnionValue`, `AppIntentsTesting`) is in Apple's `app-intents-whats-new-27`; checklist and pitfalls are in `frameworks/app-intents-shortcuts.md`. Kept here:

| API | Avail. | What to do |
|---|---|---|
| SiriKit `Intents` note/task types (`INCreateNoteIntent`, `INAddTasksIntent` …) deprecated → Notes/Reminders App Schema domains; `calendar.deleteEvents` renamed `calendar.deleteEvent`; old search schema deprecated for `.system.searchInApp` | iOS 27 | Migrate remaining SiriKit domains; renamed schema actions break builds. |
| Foundation Models: `LanguageModel` protocol, `LanguageModelSession(model: some LanguageModel …)`, `PrivateCloudComputeLanguageModel`, `DynamicProfile`, image `Attachment`, `OCRTool` / `BarcodeReaderTool` (Vision), reasoning levels, `Usage` token counts | iOS 27 | Same session API for on-device, PCC and third-party models. PCC free tier depends on Small Business Program and download count; **verify** terms. |
| `Evaluations` framework, Foundation Models instrument | Xcode 27 | Test prompts/tools; profile tokens and latency. |
| Core AI framework (bring your own models); background Neural Engine needs `com.apple.developer.background-tasks.continued-processing.inference` | iOS 27 | Core ML still works; Core AI is the new path for custom models. |

## 7. WidgetKit, Live Activities, Controls

- `WidgetFamily.systemExtraLargePortrait` now on iOS/iPadOS 27 (was visionOS 26). Add via `.supportedFamilies` only if the layout really uses 4×6.
- `ActivityFamily`/`ActivityKit`: no new iOS 27 symbols found; WidgetKit adds `isDynamicIslandLimitedInWidth` (environment) **verify** semantics.
- Previews: `PreviewContext` / `previewContext` deprecated; use `#Preview(as:) { } timeline:`. The Preview MCP tool can render widget timelines and Live Activity states.
- "Widgets customizable through App Intents and dynamic styling": WWDC page claim, no new symbol found. **verify**

## 8. StoreKit

| API | Avail. | What to do |
|---|---|---|
| Offer-code redemption returns `VerificationResult<Transaction>` | iOS 27 | Handle the result instead of waiting on `Transaction.updates` only. |
| Subscription Bundles and Suites: new `Product.ProductType` values, `Product.SubscriptionInfo.BundledSubscription` | iOS 27 | Merchandise bundles; test in StoreKit config. |
| `Transaction.OwnershipType.assigned`, `RevocationType.assignmentRevoked` (volume purchases) | iOS 27 | Treat assigned transactions as entitlements. |
| Xcode: offer-code config UI, Bundles/Suites, volume-purchase transactions in Transaction Manager | Xcode 27 | — |

## 9. Other frameworks and deprecations

- **On-Demand Resources** (`NSBundleResourceRequest`) deprecated → **Background Assets** (managed asset packs; localized packs; Xcode can serve packs while debugging).
- **MetricKit**: `MetricManager` (Swift, `AsyncStream` of `MetricReport` / `DiagnosticReport`) replaces `MXMetricManager` & co for new code; `MemoryExceptionDiagnostic`, `StateReporting` framework.
- **MultipeerConnectivity** deprecated → Network framework.
- **BackgroundTasks**: synchronous `submit(_:)` deprecated → `try await submit(_:)` / completion-handler form.
- **NSItemProvider**: type-identifier APIs (`initWithItem:typeIdentifier:`, `registerItemForTypeIdentifier:loadHandler:`, `loadItemForTypeIdentifier:…`) deprecated → `init(object:)`, `registerObject(ofClass:visibility:loadHandler:)`, `loadObject(ofClass:)`.
- **CoreLocation**: `headingOrientation` → `headingBody` (`UIView` conforms to CoreMotion/CoreLocation Body protocols).
- **PhotoKit**: `PHAssetResource.originalFilename` → nullable `filename`.
- **HealthKit**: limited vs full history permission; menopause types; heart-rate/cycling power zones.
- **Foundation**: `volumeAvailableCapacityKey` rounded to 3 significant digits.
- **AVFoundation**: many sample-buffer and asset reader/writer APIs deprecated for async receiver APIs.
- **TLS**: system processes (MDM, app install, updates) now require ATS-grade TLS 1.2+ on servers.

## 10. Swift 6.3 (Mar 2026) and 6.4 (Sep 2026, ships in Xcode 27)

| Feature | Version | What to do |
|---|---|---|
| Module selectors `ModuleA::name` | 6.3 | Disambiguate clashing names (SDK interfaces now print `SwiftUICore::View`). |
| `@c`, `@c @implementation`, `@specialize`, `@inline(always)`, `@export(implementation)` | 6.3 | Mostly library code. |
| Swift Testing: `Issue.record(…, severity: .warning)`, `Test.cancel()`, image attachments | 6.3 | — |
| `@available(anyAppleOS 27, *)` / `#available(anyAppleOS 27, *)` | 6.4 | One version across Apple OSes (26+ only). |
| `@diagnose` attribute (per-declaration warning control) | 6.4 | Replace blanket warning suppression. |
| `await` in `defer`; `withTaskCancellationShield { }` | 6.4 (shield needs iOS 27 runtime) | Cleanup that must finish even when cancelled. |
| `some P?` / `any P?` without parentheses | 6.4 | — |
| `withContinuousObservation(options:)` (`.willSet/.didSet/.deinit`) | 6.4, iOS 27 | Fine-grained `@Observable` change streams; `Observations` (iOS 26) still fine. |
| `XCTAssert` inside Swift Testing and `#expect` inside XCTest; `CustomTestReflectable`; `swift test --repeat-until` | 6.4 / Xcode 27 | Migrate tests gradually. |
| Default concurrency settings for new projects | — | No change confirmed vs Xcode 26 (main-actor default isolation was introduced there). **verify** |

## 11. Xcode 27 tooling

- **Agents**: coding assistant moved to the editor area; plans as editable Markdown; plug-ins with skills/MCP/ACP agents; Apple specialists (localization, UIKit resizing, accessibility); `xcrun agent skills export`. Xcode MCP server can boot simulators, tap, screenshot, debug, edit build settings/Info.plist, translate String Catalogs. Preview: `sudo xcrun mcp-server enable` (runs without an open workspace).
- **Previews**: `PreviewProvider` and `.previewDevice/.previewLayout/.previewDisplayName/.previewInterfaceOrientation` deprecated; `#Preview(arguments:)` grids; resizable canvas; locale, Increase Contrast and Control Borders overrides.
- **Device Hub** is where simulators and devices are driven (secondary sources say it replaces the Simulator app, **verify**); 27.2 adds shake, memory pressure, slow animations, iPhone Duo, Wi-Fi pairing.
- **simctl**: new `reboot`; `simctl ui` still only `appearance`, `increase_contrast`, `content_size`. 27.2 known issue: `simctl clone` can fail (see 27.2 notes).
- **Testing**: test-plan crash severity for UI tests; launch-test template with `runsForEachTargetApplicationUIConfiguration`; `XCUIVoiceOverService`.
- **Instruments**: Swift Executors, Swift Task Collections, Foundation Models instrument, `xctrace record --recording-options`.
- **Organizer**: Hitches replaces Scrolling; storage metrics; AI "Generate Recommendations".
- **Project format** (27.2): optional JSON `.xcproj`, easier for agents and merges; opens in any Xcode 27.
- **Localization**: "do not translate" comments become Don't Translate; agent translation from the String Catalog editor.

## Changed since iOS 26 (advice that is now wrong)

1. "Add `UIDesignRequiresCompatibility` to postpone Liquid Glass": ignored when building with the iOS 27 SDK.
2. "`UIRequiresFullScreen` opts you out of resizing": not with SDK 27; iPhone apps resize too (Mirroring, on iPad, Duo).
3. "Scene lifecycle is recommended": it is required; non-scene apps don't launch.
4. "Branch on idiom/orientation" or "use `UIScreen.main`": wrong for iPhone apps now; use size classes and `windowScene.effectiveGeometry`.
5. "`@State private var model = Model()` re-creates the model": no longer true with Xcode 27's `@State` macro. `self.x = …` in `init` alongside an initial value is ignored or fails to compile: drop the initial value and assign only in `init`.
6. Bar minimization: use `toolbarMinimizationBehavior` (SwiftUI) / `navigationBarMinimization` (UIKit), new in 27; ignore older pre-release names like `toolbarMinimizeBehavior`.
7. New document apps: `Document` (`ReadableDocument` / `WritableDocument`); `FileDocument` / `ReferenceFileDocument` still work but are slated for future deprecation.
8. `.textFieldStyle(.roundedBorder)` → `.bordered` (+ `textInputBorderShape`). `statusBarHidden` → `toolbarVisibility(_:for: .statusBar)`.
9. `PreviewProvider` and preview modifiers: deprecated, not merely old-fashioned.
10. "Check `canOpenURL` first": deprecated; just open and handle failure.
11. On-Demand Resources: deprecated; use Background Assets.
12. `MXMetricManager` subscribers: legacy; use `MetricManager`.
13. Menu item icons everywhere: hidden by default in iPadOS menu bars; opt in deliberately.
14. "UIView has 8 pt default margins": zero on iOS 27.1+.
15. "Bars are always horizontal at top/bottom": vertical bars exist (`toolbarVerticalEdge`, `verticalBarEdge`).
16. "Use a custom image cache for `AsyncImage`": it HTTP-caches by default now.
