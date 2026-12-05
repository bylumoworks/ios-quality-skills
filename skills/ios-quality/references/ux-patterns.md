# UX patterns (checked against iOS 27.2 SDK, Dec 2026 / Swift 6, SwiftUI-first)

How an app *feels*: fast, predictable, recoverable, native. Distilled and modernized from the UX volume of
"A Best-in-Class iOS App" (Jordan Morgan), rewritten in our own words. Book-era code (iOS 16, GCD/Combine,
ObservableObject, PreviewProvider) is replaced with current APIs. Anything marked **verify** is
plausible but unconfirmed: check the SDK headers or docs before relying on it. `PreviewProvider` is deprecated in
Xcode 27, so every preview here uses `#Preview`.

Apple docs: [HIG: Patterns](https://developer.apple.com/design/human-interface-guidelines/patterns) ·
[SwiftUI](https://developer.apple.com/documentation/swiftui) · [MetricKit](https://developer.apple.com/documentation/metrickit) ·
[iOS 27 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27-release-notes)

Start with the review checklist; open other sections only when a checklist item or the task points there (search for the heading).

## Contents
1 Review checklist · 2 Onboarding · 3 Launch time & performance · 4 Loading, empty & error states · 5 Search ·
6 State restoration · 7 Navigation transitions & sheets · 8 Localization · 9 Micro-animations & haptics ·
10 Undo & redo · 11 Context menus & menus · 12 Reloading data · 13 Hardware keyboard & pointer (iPad) · 14 Handoff ·
15 Text that works · 16 SF Symbols · 17 Data in & out · 18 Paywalls & IAP UX · 19 App website, AASA, Open Graph

## 1. Review checklist

#### Onboarding & launch
- [ ] Onboarding is skippable, a few screens at most, no forced sign-up, reachable again from Settings.
- [ ] No network call, large asset load or synchronous disk work blocks first frame (App Launch instrument clean).
- [ ] Launch measured on Release build, cold launch, oldest supported device.
#### Performance
- [ ] Long scrolling content uses `List` or `Lazy*Stack`, not eager `VStack` in a `ScrollView`.
- [ ] Images are downsampled to display size off the main actor; no full-res photos in thumbnails.
- [ ] No expensive work (decoding, sorting, formatting large sets) in `body` or computed properties read by `body`.
- [ ] Heavy work is off the main actor (actor / detached task; `@concurrent` only on Xcode 26 toolchains), UI updates back on `@MainActor`.
#### States
- [ ] Every data screen handles loading, empty, error and content; empty uses `ContentUnavailableView`.
- [ ] Error messages say what happened and what to do; there is a Retry action.
- [ ] Long loads (>~5 s) add reassurance text; measurable loads show determinate progress.
- [ ] Pull-to-refresh (`.refreshable`) only refreshes existing content; it is not the initial loader.
#### Navigation & restoration
- [ ] Search uses `.searchable` (system field, clear button, suggestions); no hand-rolled search `TextField`.
- [ ] A late response for an older query can never replace the results of the current one (generation/query guard at the write).
- [ ] Selected tab and navigation path survive relaunch (`@SceneStorage` + Codable `NavigationPath`).
- [ ] Modals have an explicit Cancel/Done; sheets use detents where partial height fits the task.
- [ ] Custom transitions only where zoom/sheet/push can't express it; they are interruptible.
#### Content & input
- [ ] All user-facing strings are in a String Catalog; plurals use plural variations, not `count == 1` checks.
- [ ] Dates, numbers, currency, measurements use `FormatStyle` (`.formatted`), never string concatenation.
- [ ] Tested with Double-Length and Right-to-Left pseudolanguages and max Dynamic Type (AX5).
- [ ] Text uses Dynamic Type styles, wraps instead of truncating; screens scroll at AX sizes.
- [ ] Text fields set `textContentType`, keyboard type and submit label.
- [ ] Forms that are filled repeatedly (a new set, a new entry) open with focus in the first field (`@FocusState` set in `.task`, not on edits of existing items). Number and decimal pads have no Return key: add a keyboard toolbar with Next and Done.
- [ ] A rejected save shows its message next to the field it's about, scrolls it above the keyboard, moves focus to that field and announces it to VoiceOver; the user's input stays. A message appended at the end of a long form is invisible at large text sizes.
- [ ] SF Symbols sized via font, not `.frame`; rendering mode chosen deliberately.
#### Feedback
- [ ] Haptics only on meaningful outcomes (`.sensoryFeedback`), not on every tap.
- [ ] Animations are short (<~0.4 s typical, <1 s max), purposeful, and respect Reduce Motion.
- [ ] Data changes animate (`.animation(_:value:)` / diffable `apply(animatingDifferences:)`); no blink reloads.
- [ ] Destructive actions are undoable (UndoManager) or confirmed; undo titles are named ("Undo Delete Note").
#### Menus, keyboard, pointer
- [ ] Context menus: high-value items, destructive last, at most one submenu level; every item also reachable elsewhere.
- [ ] iPad: key actions have `.keyboardShortcut`; arrow/Tab/Return focus navigation works in lists.
- [ ] Custom tappable views have hover/pointer effects on iPad where they lack a system one.
#### Data & money
- [ ] Shareable models conform to `Transferable`; share via `ShareLink`, not a custom share UI.
- [ ] Paywall has a visible close button, restore purchases, honest trial timeline, and in-app manage/refund paths.
- [ ] Purchase flow tested for cancelled, pending (Ask to Buy), restored and revoked transactions; delivery is idempotent before `finish()`.
- [ ] Imports and migrations key records by stable ID, never by display text.
- [ ] Universal links: AASA served correctly; Associated Domains entitlement matches.

## 2. Onboarding

Goal: get the user to value in seconds.

- DO limit to value points that matter (around three) and one primary button, because each extra page loses people.
- DO provide a visible Skip/Close on every onboarding screen, because trapped users quit.
- DO defer account creation until an action actually needs an account, because sign-up walls kill trial.
- DO let users re-open onboarding/demo content later (Settings row), because skipped info is sometimes needed.
- DO make onboarding screens scroll and honor Dynamic Type, landscape and iPad, because first impressions include
  accessibility users.
- DO keep legal links small at the bottom (no blocking T&C modal) and prefetch media; never spin in onboarding.
- DO use TipKit (iOS 17+) for in-context feature discovery instead of a feature carousel up front.
- DON'T show onboarding on every update; use a separate, dismissible "What's New" only for meaningful releases.

```swift
@main
struct MyApp: App {
    @AppStorage("didCompleteOnboarding") private var didCompleteOnboarding = false

    var body: some Scene {
        WindowGroup {
            if didCompleteOnboarding {
                RootView()
            } else {
                OnboardingView { didCompleteOnboarding = true }  // Skip and Continue both call this
            }
        }
    }
}
```

- Optional: mirror the flag to `NSUbiquitousKeyValueStore` so reinstalls/new devices skip onboarding. It may not have
  synced at first launch, so the local flag stays authoritative and Skip must always work.

## 3. Launch time and performance

### Launch
Target: first interactive frame fast enough to feel instant (Apple has cited ~400 ms; treat as a goal, not a spec).

- DO measure cold launches on a Release build, on the oldest supported device, with network off, because Debug
  and warm launches lie.
- DO keep `App.init`, `application(_:didFinishLaunchingWithOptions:)` and scene connect minimal; start network,
  analytics, migrations from `.task` after first frame, because launch callbacks block the first frame.
- DO avoid `+load`/static initializers and `dlopen`; trim unused dynamic frameworks (prefer static linking where possible).
- DO make the first screen cheap: show cached data or a lightweight placeholder, then fill in.
- iOS prewarming may run launch up to `main` early, so in-app timestamps don't equal perceived launch.

Measuring:
- Instruments > App Launch template (look for main-thread blocking first).
- XCTest: `measure(metrics: [XCTApplicationLaunchMetric()]) { XCUIApplication().launch() }`.
- Xcode Organizer: Launch Time, Hangs, Scrolling (hitch rate), Memory, from opted-in users.
- MetricKit: on iOS 27+ use the Swift `MetricManager` (iOS 27), which delivers metric and diagnostic reports
  (launch, hang, hitch histograms; crash/hang call stacks) through the async sequences `metricReports` and
  `diagnosticReports`; iterate them in a long-lived `Task`. `MXMetricManager` +
  `MXMetricManagerSubscriber` (daily `MXMetricPayload` / `MXDiagnosticPayload`) still work and remain the path for
  earlier deployment targets; the header marks them for future deprecation. Rebuild with the 27 SDK: the hitch metric
  types changed (`HitchTimeMetric.ratio`, `scrollHitchTime` removed from Swift) and old binaries can crash at launch.
- Organizer (Xcode 27): the Hitches pane replaces Scrolling.

### Main-thread rules (Swift 6)
- UI and view models: `@MainActor` (Xcode 26 new projects default to main-actor isolation; check the
  "Default Actor Isolation" build setting).
- Awaiting an async Apple API (`URLSession.data(from:)`, `JSONDecoder` on small payloads) does not block the main
  actor; no special annotation is needed for ordinary network calls.
- Offload real CPU work (big decodes, image processing, sorting large sets) with an actor, `Task.detached`, or a
  `@concurrent` async function. `@concurrent` needs the Swift 6.2 compiler (Xcode 26): it is a toolchain
  requirement, not a deployment-target one, so `if #available` cannot rescue it. Use it only after confirming the
  project builds with Xcode 26 (see SKILL.md, step 2); otherwise use `Task.detached` or an actor. With
  approachable-concurrency settings, a plain `nonisolated async` func runs on the caller's actor, so it does NOT
  leave the main actor by itself. **verify** your project's concurrency flags.
- Don't wrap everything off-main preemptively; profile, then move the measured hot spots.
- Never `Thread.sleep`, sync `Data(contentsOf:)` on remote URLs, or semaphores waiting on async work on main.

### Scrolling
Frame budget: ~16.7 ms at 60 Hz, ~8.3 ms at 120 Hz (ProMotion).
- DO use `List` or `LazyVStack`/`LazyVGrid` inside `ScrollView` for long content, because eager stacks build every row.
- DO give `ForEach` stable `Identifiable` IDs, because unstable IDs cause full rebuilds and broken animations.
- DO keep row views small with narrow dependencies; with `@Observable`, views only update for properties they read.
- DO precompute formatted strings/derived data in the model, not in `body`.
- UIKit: use diffable data sources, cell registration, `prefetchDataSource`; opaque cell backgrounds; cache heights only
  if self-sizing proves slow.
- Fall back to `UICollectionView` via representable only when profiling shows SwiftUI can't keep up.
- Tools: Instruments Animation Hitches, Time Profiler, Hangs, SwiftUI instrument (body updates; much improved in
  Xcode 26). Simulator > Debug > Color Blended Layers for unnecessary transparency.

### Image downsampling
Decoded image memory = width x height x 4 bytes (a 4000x3000 photo is ~48 MB) regardless of file size.

```swift
// Off the main actor; size in pixels = points x display scale
func thumbnail(for data: Data, maxPixelSize: CGFloat) -> CGImage? {
    let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
    guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }
    let options = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceShouldCacheImmediately: true,      // decode now, not on main during render
        kCGImageSourceCreateThumbnailWithTransform: true, // respect EXIF orientation
        kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
    ] as CFDictionary
    return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
}
```
- Simpler (iOS 15+): `await image.byPreparingThumbnail(ofSize:)` or `image.preparingThumbnail(of:)`.
- Cache results (`NSCache`) keyed by URL + size. Asset-catalog images are already optimized.

## 4. Loading, empty and error states

Every async screen has four states (loading, empty, error, content); model them as an enum, not three Bools.

- DO use an indeterminate `ProgressView()` for short waits (a few seconds) and a determinate
  `ProgressView(value:total:)` or `ProgressView(progress)` (`Foundation.Progress`) when work is measurable or long.
- DO add reassurance text after ~5 s ("Still working, large libraries take a minute") and smooth progress
  that never jumps backward, because truthful progress builds trust.
- DO chunk unknown-size work into countable steps ("2 of 4 albums").
- DO place the indicator where the content will appear, sized to its importance; don't block the whole screen for
  a partial load.
- DO show cached content immediately and refresh in the background; spinners are a last resort.
- DON'T use `.refreshable` as the initial loader; it's for user-initiated refresh of content already shown.
- Skeleton/redacted placeholders (`.redacted(reason: .placeholder)`) are acceptable when the layout really matches
  the final content; otherwise they mislead.

Empty and error states (iOS 17+ `ContentUnavailableView`; UIKit `UIContentUnavailableConfiguration` assigned to
`contentUnavailableConfiguration`, refreshed in `updateContentUnavailableConfiguration(using:)`):

```swift
List(notes) { NoteRow(note: $0) }
    .overlay {
        if notes.isEmpty {
            ContentUnavailableView {
                Label("No Notes", systemImage: "note.text")
            } description: {
                Text("Notes you create appear here.")
            } actions: {
                Button("New Note", action: createNote)
                    .buttonStyle(.borderedProminent)
            }
        }
    }
```

- DO use `.overlay` for empty states so the `List` keeps its layout and the message centers.
- DO use `ContentUnavailableView.search(text: query)` for "no results".
- DO make empty states point to the next action (create, import, change filters).
- Error copy: what happened, in human words, plus what to do ("Couldn't load your library. Check your connection
  and try again." + Retry). Never show raw `error.localizedDescription` from a decoding error.
- Offline: keep showing stale data with a subtle "Last updated 5 min ago", not a blocking alert.

## 5. Search

- DO use the system search field: SwiftUI `.searchable`, UIKit `UISearchController`, because users know its
  placement, clear button, Cancel, and keyboard behavior.
- DO tell VoiceOver users the outcome when results arrive asynchronously — the count, "no results" with the next
  step, or the error — with `AccessibilityNotification.Announcement`, because a silent list update looks like
  nothing happened. Give each row's action button the item's name ("Add *Title* to shelf"), not one shared label.
- DO include the user's own items in search when the catalog may not know them (manually added or imported records),
  so search never dead-ends with an offer to add a duplicate.
- DO show suggestions/recents on focus, results while typing, and `ContentUnavailableView.search` for none.
- DO write a specific prompt ("Search recipes or ingredients"), not just "Search".
- DO show progress for network search and debounce queries with `.task(id: query)` + `try await Task.sleep`.
- DO limit scopes to ~3; more facets belong in a filter menu (≤ ~5 options) or a filter sheet.
- DO guard the place where results are written, not only the task that fetches them. `.task(id:)` cancels the
  superseded search, but a network client, database query or third-party SDK may ignore cancellation and still return
  late. Stamp each request with a generation number (or the query it was made for) and drop any result whose stamp is no
  longer current; otherwise typing "ca" then "cat" can end with the "ca" results on screen.
  ```swift
  @MainActor @Observable final class SearchModel {
      private(set) var results: [Recipe] = []
      private var generation = 0

      func search(_ query: String) async {
          generation += 1
          let mine = generation
          let response = try? await index.matches(for: query)       // may finish after a newer search
          guard mine == generation, let found = response else { return } // stale: a newer query owns the screen
          results = found
      }
  }
  ```
- DO model the search states explicitly: initial (recents/suggestions), loading, previous or cached results shown while a
  refresh runs, no matches, and error with Retry. Keep text, scope and tokens in one value so clearing them all returns
  exactly the unfiltered list.
- If the search field is hidden until scroll, keep it reachable for VoiceOver users (UIKit:
  `hidesSearchBarWhenScrolling = false` when VoiceOver is on).

```swift
@State private var query = ""
@State private var tokens: [RecipeToken] = []
@State private var scope: Course = .all

NavigationStack {
    ResultsList(query: query, tokens: tokens, scope: scope)
        .searchable(text: $query, tokens: $tokens, prompt: "Recipes or ingredients") { token in
            Label(token.title, systemImage: token.symbol)
        }                                                  // tokens: iOS 16+
        .searchSuggestions {
            ForEach(suggestions) { s in
                Text(s.title).searchCompletion(s.token)    // completing with a token adds it
            }
        }
        .searchScopes($scope) {                            // iOS 16+
            ForEach(Course.allCases) { Text($0.title).tag($0) }
        }
        .task(id: query) { await search() }               // cancels previous search automatically
}
```

iOS 26 notes (Liquid Glass):
- On iPhone, `.searchable` in a `NavigationStack` places the field in the bottom toolbar area by default; let the
  system place it rather than forcing a custom bar. **verify** placement per context.
- A dedicated search tab: `Tab(role: .search) { SearchView() }` (iOS 18+); on iOS 26 it renders as a separate
  search button that morphs into the field.
- `.searchToolbarBehavior(.minimize)` to collapse the field to a button (iOS 26).
- Programmatic focus: `.searchFocused($isFocused)` (iOS 18+).

## 6. State restoration

Restore the *task*, not pixel state: selected tab, navigation path, draft text, selected item. Not scroll offsets.

```swift
struct RootView: View {
    @SceneStorage("selectedTab") private var selectedTab = AppTab.library
    @SceneStorage("navPath") private var navPathData: Data?
    @State private var path = NavigationPath()

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Library", systemImage: "books.vertical", value: AppTab.library) {
                NavigationStack(path: $path) {
                    LibraryView()
                        .navigationDestination(for: Book.ID.self) { BookDetail(id: $0) }
                }
            }
            // ...
        }
        .task {
            guard let navPathData,
                  let rep = try? JSONDecoder().decode(NavigationPath.CodableRepresentation.self, from: navPathData)
            else { return }
            path = NavigationPath(rep)
        }
        .onChange(of: path) {
            navPathData = path.codable.flatMap { try? JSONEncoder().encode($0) }
        }
    }
}
```

- DO push IDs (`Book.ID`), not models, onto the path, because IDs are Codable, small and survive data changes;
  `path.codable` is nil if any element isn't Codable.
- DO keep `@SceneStorage` small and non-sensitive (it is per scene, not encrypted, not for models).
- DO handle restored IDs that no longer exist (show the list, not a crash).
- DO clamp a restored or programmatic `TabView` selection to a tab that is currently visible: with the iOS 27 SDK,
  selecting a hidden or unavailable tab can crash (for example a tab hidden by a feature flag or by the user's tab
  customization).
- Alternatively use a typed `[Route]` array where `Route: Codable, Hashable` and store it the same way.
- UIKit: give each scene an `NSUserActivity` (type listed in Info.plist `NSUserActivityTypes`), return it from
  `stateRestorationActivity(for:)`, read `session.stateRestorationActivity` in `scene(_:willConnectTo:options:)`.
  `userInfo` takes property-list types only; store IDs. Classic view-controller restoration identifiers are legacy.
- Testing: background the app (Home), then stop and re-run from Xcode. Force-quitting from the app switcher discards
  saved state by design, and so does a crash at launch.

## 7. Navigation transitions and sheets

Prefer, in order: standard push -> zoom transition -> sheet with detents -> custom transition.

Zoom transitions (iOS 18+), great for grid-to-detail:
```swift
@Namespace private var zoom

NavigationStack {
    LazyVGrid(columns: columns) {
        ForEach(photos) { photo in
            NavigationLink(value: photo.id) {
                PhotoThumb(photo: photo)
                    .matchedTransitionSource(id: photo.id, in: zoom)
            }
        }
    }
    .navigationDestination(for: Photo.ID.self) { id in
        PhotoDetail(id: id)
            .navigationTransition(.zoom(sourceID: id, in: zoom))
    }
}
```
- Works for `.sheet` / `.fullScreenCover` content too. UIKit: `detail.preferredTransition = .zoom { _ in sourceView }`.
- The zoom is interactive (swipe/pinch to dismiss) for free; don't block it with conflicting gestures.

Sheets:
- DO use `.presentationDetents([.medium, .large])` (iOS 16+) for tools that benefit from seeing context underneath.
- `.presentationBackgroundInteraction(.enabled(upThrough: .medium))` (16.4+) lets users interact with the view behind.
- iOS 26: partial-height sheets get a Liquid Glass background automatically; don't override with an opaque
  `.presentationBackground` unless needed. **verify** visual details.
- DO add a Cancel/Done (`ToolbarItem(placement: .cancellationAction / .confirmationAction)`) to any sheet with edits,
  and `.interactiveDismissDisabled(hasUnsavedChanges)` plus a confirmation when dismissal would lose work.
- `fullScreenCover` only for immersive/self-contained flows, always with an explicit close.
- UIKit: `sheetPresentationController?.detents = [.medium(), .large()]`, `prefersGrabberVisible = true`.

Custom UIKit transitions (only when the above can't express the design): transitioning delegate (held strongly) +
`UIViewControllerAnimatedTransitioning` animator, optional `UIPresentationController` (sizing, dimming) and
interactive driver (`UIPercentDrivenInteractiveTransition` / `UIViewPropertyAnimator`).
- DO always call `completeTransition(!transitionContext.transitionWasCancelled)`, keep durations near system
  (~0.3-0.5 s), make them interruptible, and cross-fade under Reduce Motion.
- `.overFullScreen` keeps the presenter's views (translucent overlays); `.fullScreen` removes them.
- In-view hero animations: `matchedGeometryEffect` (for navigation, use zoom).

## 8. Localization

- DO remove String Catalog keys your change made unused (Xcode marks them stale after a build), so translators don't
  keep maintaining dead strings.
- DO put every user-facing string in a String Catalog (`.xcstrings`, Xcode 15+). SwiftUI `Text("Literal")` and
  `String(localized:)` / `LocalizedStringResource` (iOS 16+) are extracted automatically on build.
- DO add a translator comment when meaning is ambiguous: `String(localized: "Open", comment: "Button: open the file")`.
- DO interpolate counts and use catalog plural variations ("Vary by Plural"), because languages have up to six plural
  forms; never `count == 1 ? "item" : "items"`.
- DO format with `FormatStyle` (iOS 15+): `date.formatted(date: .abbreviated, time: .shortened)`,
  `price.formatted(.currency(code: currencyCode))`, `distance.formatted(.measurement(width: .abbreviated))`,
  `0.42.formatted(.percent)`, `Text(date, style: .relative)`, `names.formatted(.list(type: .and))`.
- DO make day labels ("Today", "Yesterday") calendar-based. `Text(date, style: .relative)`, `RelativeDateTimeFormatter`
  and `.formatted(.relative(presentation:))` measure *elapsed time*, so a message from 23:00 yesterday viewed at 08:00
  reads "9 hours ago", never "Yesterday". For Mail-style lists decide by calendar day, then format per locale:
  ```swift
  func listDate(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
      if calendar.isDate(date, inSameDayAs: now) { return date.formatted(date: .omitted, time: .shortened) }
      let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                         to: calendar.startOfDay(for: now)).day ?? .max
      if days == 1 {
          let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .none
          f.doesRelativeDateFormatting = true                // localized "Yesterday"; cache it in real code
          return f.string(from: date)
      }
      if days < 7 { return date.formatted(.dateTime.weekday(.wide)) }
      return date.formatted(date: .numeric, time: .omitted)
  }
  ```
  Test just after midnight, across a DST change and in another time zone. Use elapsed-time phrasing ("5 min ago")
  only where elapsed time is the point (activity feeds, "last synced").
- DON'T compute recurring wall-clock times (a daily 09:00 reminder, a weekly class) by adding fixed seconds
  (`86_400`, `604_800`). Across a daylight-saving change the result drifts by an hour. Step in calendar units instead:
  `calendar.date(byAdding: .day, value: 1, to: date)` or `calendar.nextDate(after:matching:matchingPolicy:)`, on a
  `Calendar` whose `timeZone` is set explicitly to the zone the time belongs to (the user's, or the event's).
- DO decide, as a product rule, what happens to a local time that doesn't exist on spring-forward day (02:30) or occurs
  twice on fall-back day, pick the matching `matchingPolicy` / `repeatedTimePolicy`, and unit-test fixed dates on both
  sides of a transition in a named time zone.
- DO use `Measurement<UnitLength>` etc. so units convert per locale; never hardcode "km" or "mi".
- DO use leading/trailing (never left/right) and `.natural` alignment in UIKit; SwiftUI mirrors automatically. Mirror
  directional images (`Image(...).flipsForRightToLeftLayoutDirection(true)`); SF Symbols like `chevron.forward`
  mirror themselves.
- DO let text grow: no fixed widths on labels, allow wrapping, test German/Finnish/Turkish lengths.
- DO keep alert and confirmation-dialog titles short in languages with long words (Turkish, German, Finnish): at
  accessibility text sizes the system breaks long words mid-word in alerts, dialogs and capsule "pills", and you can't
  control hyphenation there. Put the detail in the message, not the title; check the longest locale at AX5. In your own
  views, let pills and badges wrap or switch to a plain label at accessibility sizes instead of squeezing the word.
- DON'T concatenate sentence fragments; localize the whole sentence with placeholders, since word order varies.
- DON'T assume colors or icons carry the same meaning in every region.

Testing:
- Scheme > Run > Options > App Language: Double-Length Pseudolanguage, Right-to-Left Pseudolanguage, Accented, Bounded
  String; App Region for formats. Or launch args: `-AppleLanguages "(ar)"`, `-AppleLocale ar_SA`,
  `-NSForceRightToLeftWritingDirection YES`, `-NSDoubleLocalizedStrings YES` (the book drops the trailing "s"),
  `-NSShowNonLocalizedStrings YES` (unlocalized strings shown in caps).
- Previews: `.environment(\.layoutDirection, .rightToLeft)` and `.environment(\.locale, Locale(identifier: "de"))`.

## 9. Micro-animations and haptics

Animations: to inform (state change), reinforce (action registered), direct attention, or delight (rarely).
- DO let continuously changing input settle before doing expensive work. A drag across a rating or slider should
  update a local draft on every step but save to storage, reload widgets or render share images once the value stops
  changing (a few hundred ms) — and also when the screen closes, so a quick exit still keeps the value. Only writing
  "when the value changes" still writes on every step of a drag.
- DO keep them short (most 0.2-0.4 s; under 1 s always) and use springs (`.spring`, `.snappy`, `.bouncy`) for
  physical feel.
- DO honor Reduce Motion: `@Environment(\.accessibilityReduceMotion)`; swap movement for opacity.
- DO use built-in content transitions: `.contentTransition(.numericText())` for counters,
  `.contentTransition(.symbolEffect(.replace))` for symbol swaps, `.transition(.blurReplace)` (iOS 17+).
- DON'T animate things people see hundreds of times with flourish; delight wears into annoyance.
- `PhaseAnimator` / `KeyframeAnimator` (iOS 17+) for multi-step effects (e.g., a shake on invalid input).

Haptics: reinforce meaningful outcomes, not every tap (system buttons don't buzz).
```swift
Button("Save", action: save)
    .sensoryFeedback(.success, trigger: saveCount)          // iOS 17+

Picker("Size", selection: $size) { ... }
    .sensoryFeedback(.selection, trigger: size)

// Conditional: only on failure
.sensoryFeedback(trigger: result) { _, new in
    new == .failed ? .error : nil
}
```
- Feedback kinds: `.success`, `.warning`, `.error` (async outcomes); `.selection` (discrete value changes);
  `.impact(weight:intensity:)` / `.impact(flexibility:intensity:)` (snaps, collisions); `.increase`/`.decrease`;
  `.start`/`.stop`; `.alignment`, `.levelChange`.
- UIKit: `UINotificationFeedbackGenerator`, `UIImpactFeedbackGenerator(style:)`, `UISelectionFeedbackGenerator`;
  call `prepare()` shortly before triggering to cut latency. iOS 17.5 added view-anchored initializers
  (`UIImpactFeedbackGenerator(style:view:)`, `impactOccurred(at:)`).
- Custom patterns: Core Haptics (`CHHapticEngine`, AHAP files). Check `CHHapticEngine.capabilitiesForHardware()`.
- Pair haptics with a visual change (users with haptics off, iPads without a Taptic Engine).
- An in-app haptics toggle is optional; the system setting already applies to system feedback.

## 10. Undo and redo

Users expect undo from shake, three-finger swipe/double-tap, ⌘Z and ⇧⌘Z (redo; the book wrongly says ⌘R).
- DO register the inverse inside every mutating method, because then every entry point (button, menu, gesture) undoes.
- DO name actions (`setActionName("Delete Note")`) so menus read "Undo Delete Note".
- DO prefer undo over confirmation for reversible destructive actions; confirm only when undo is impossible.
- DO bind undo/redo button state to `undoManager.canUndo` / `canRedo`, not your own flags.
- DO briefly highlight/scroll to what changed after undo/redo.
- DO balance `beginUndoGrouping()` / `endUndoGrouping()` (unbalanced throws) for multi-step "single" actions.
- SwiftData (iOS 17+): `.modelContainer(for: Note.self, isUndoEnabled: true)` wires the context to the window's
  undo manager automatically.

```swift
@MainActor @Observable
final class NotesStore {
    var notes: [Note] = []

    func delete(_ note: Note, undoManager: UndoManager?) {
        guard let index = notes.firstIndex(of: note) else { return }
        notes.remove(at: index)
        undoManager?.registerUndo(withTarget: self) { store in
            store.insert(note, at: index, undoManager: undoManager)
        }
        undoManager?.setActionName(String(localized: "Delete Note"))
    }

    func insert(_ note: Note, at index: Int, undoManager: UndoManager?) {
        notes.insert(note, at: min(index, notes.count))
        undoManager?.registerUndo(withTarget: self) { store in
            store.delete(note, undoManager: undoManager)
        }
        undoManager?.setActionName(String(localized: "Delete Note"))
    }
}
// In the view: @Environment(\.undoManager) private var undoManager
```
- Swift 6: in current SDKs (checked against iOS 27) `registerUndo(withTarget:handler:)` takes a `@MainActor` handler, so
  the body can call main-actor code directly; on older SDKs, if the compiler complains, wrap it in `MainActor.assumeIsolated { }`.
- DON'T restore a deleted item by the array index you captured (as the minimal sketch above does) when the list can
  change before undo: sync, a new insertion, a filter or a re-sort shifts indexes and the item lands in the wrong place.
  Capture its stable ID plus the IDs of its surviving neighbors; on undo, insert after the previous neighbor if it still
  exists, else before the next one, else apply a defined fallback (for example its sort position, or the top). Insert only
  if the ID is absent so a double undo can't duplicate it.
- DO check the full cycle: undo registers its own inverse so redo works (as `insert` does above), and any new edit made
  after an undo empties the redo stack (`canRedo` becomes false).
- Validate targets still exist when undoing (sync may have removed them); don't disable system editing gestures
  (`editingInteractionConfiguration = .none`) outside canvases/games.

## 11. Context menus and menus

Context menu = actions on *an item* (long-press/right-click). Pull-down `Menu` = actions for *a screen or button*.

```swift
NoteRow(note: note)
    .contextMenu {
        Button("Pin", systemImage: "pin") { pin(note) }
        ShareLink(item: note.url)
        Divider()
        Button("Delete", systemImage: "trash", role: .destructive) { delete(note) }
    } preview: {
        NotePreview(note: note)          // optional, iOS 16+
    }
```
- DO keep menus short and high-value: ≤ ~3 `Divider()`/`Section` groups, destructive item last, one submenu level max.
- Pull-down for sort/filter: `Menu` containing a `Picker` (shows a checkmark on the current choice).
- DO ensure every menu action also exists in visible UI (toolbar, swipe action, detail screen), because long-press is
  undiscoverable.
- DO keep the same item order across screens for the same object type, because muscle memory matters.
- DO use `.contextMenu(forSelectionType:menu:primaryAction:)` (iOS 16+) on selectable `List`/`Table` for multi-select
  menus and primary (double-click/Return) action.
- `ControlGroup` for a compact row of 2-3 icon actions at the top of a menu (UIKit: `preferredElementSize = .small/.medium`, iOS 16+).
- `Menu(primaryAction:)` for a button with a default tap and long-press alternatives.
- Menu titles only for multi-selection ("3 Notes") or submenus.
- Presenting a sheet from a menu item: just set state; SwiftUI sequences dismissal. (The book's 0.33 s delay was a UIKit
  workaround; only add one if you see a glitch.)

Reordering and swipe actions outside `List` (iOS 27):
- `ForEach(items) { … }.reorderable()` inside a container with `.reorderContainer(for: Item.self) { difference in … }`
  gives drag-to-reorder in grids, stacks and custom layouts, not just `List` with `.onMove`. Apply the
  `ReorderDifference` to your model in the closure.
- `.swipeActionsContainer()` lets `.swipeActions` work on rows that aren't inside a `List`.
- Drag reordering is not automatically VoiceOver- or Switch Control-friendly. DO add "Move Up" / "Move Down" (or "Move to
  Top") as `.accessibilityAction(named:)` actions or menu items, and keep every swipe action reachable from a context menu
  or the detail screen.
- Below iOS 27, keep `List` + `.onMove` / `.swipeActions` and gate the new modifiers with `#available`.

## 12. Reloading data

Rule: show a loading indicator *and* animate the change. Never "blink" the whole list.

- SwiftUI implicit (preferred, covers every mutation site): `List { ... }.animation(.default, value: items)`.
- SwiftUI explicit: `withAnimation { items.append(new) }` when only some changes should animate.
- DON'T animate data that's available before the screen appears (cache, first render); just show it.
- DON'T animate wholesale structure swaps (one placeholder row to many sections); swap instantly or cross-fade.
- Fade from loading to content: `.transition(.opacity)` on the swapped views + animation on the state.
- `.transition` on rows works in `ForEach` inside stacks; `List` applies its own row animations.

UIKit diffable (iOS 13+):
```swift
var snapshot = NSDiffableDataSourceSnapshot<Section, Item.ID>()
snapshot.appendSections([.main])
snapshot.appendItems(items.map(\.id))
dataSource.apply(snapshot, animatingDifferences: true)
```
- Identify items by stable ID; on content-only changes call `snapshot.reconfigureItems(_:)` (iOS 15+), cheaper than
  `reloadItems` and keeps cells.
- Initial load: `applySnapshotUsingReloadData(_:)` (iOS 15+) to skip diffing.
- Never mix `reloadData()`/`performBatchUpdates` with a diffable data source.

## 13. Hardware keyboard and pointer (iPad)

Keyboard:
- DO add `.keyboardShortcut` to main actions (new, search, refresh, delete, close). Default modifier is ⌘; pass `[]`
  for bare keys. Don't collide with system shortcuts (⌘Space, ⌘Tab, ⌘H).
- DO use semantic shortcuts: `.keyboardShortcut(.defaultAction)` (Return) and `.cancelAction` (Escape) in dialogs/sheets.
- DO use `.commands { CommandMenu("Note") { ... } }` on the App scene for app-wide commands; they appear in the ⌘-hold
  overlay and the iPadOS 26 menu bar. Route to the focused window via `@FocusedValue`. **verify** iPadOS menu-bar details.
- DO make lists keyboard navigable: arrows move selection (`List(selection:)`), Return opens, Tab moves between
  areas. `@FocusState`, `.focusable()`, `.onKeyPress` (iOS 17+) for custom views.
- UIKit: build commands in `buildMenu(with:)` with `UIMenuBuilder` (shows grouped in the overlay); prefer disabling
  via `canPerformAction`/`validate(_:)` over removing; when overriding `pressesBegan`, call `super` for keys you don't
  handle. Collection/table: `allowsFocus = true`, `selectionFollowsFocus = true`, and open items in
  `performPrimaryActionForItemAt` (not `didSelect`), otherwise arrow keys open items.
- Focus debugging: launch arg `-UIFocusLookDebuggerEnabled YES` (hold Option for the tab order);
  `UIFocusDebugger.checkFocusability(for:)` in LLDB.

Pointer:
- System controls already adapt. For custom tappable views: `.hoverEffect(.highlight)` (small, icon-like) or
  `.hoverEffect(.lift)` (things with their own background). Set `.contentShape(.hoverEffect, ...)` for the shape.
- `.onHover { }` to reveal secondary controls; don't hide essential controls behind hover (touch users can't hover).
- DON'T add hover effects to large rows/cards; list rows intentionally have none.
- UIKit: `UIPointerInteraction` + `pointerInteraction(_:styleFor:)`, or `UIButton.isPointerInteractionEnabled`.
- Support trackpad multi-select (band selection is automatic in collection views that allow multiple selection), right-click
  (context menus already handle it), two-finger scroll/swipe actions.
- Test in Simulator using the pointer-capture toolbar button.

## 14. Handoff

Same Apple Account, same Team ID across apps, Bluetooth/Wi-Fi on.

```swift
// Advertise (iOS 14+). Type must be listed in Info.plist NSUserActivityTypes.
DocumentView(doc: doc)
    .userActivity("com.example.app.viewDocument") { activity in
        activity.title = doc.title
        activity.isEligibleForHandoff = true
        activity.userInfo = ["v": 1, "docID": doc.id.uuidString]
    }

// Receive, on scene root
RootView()
    .onContinueUserActivity("com.example.app.viewDocument") { activity in
        guard let raw = activity.userInfo?["docID"] as? String, let id = UUID(uuidString: raw) else { return }
        router.open(document: id)
    }
```
- DO send identifiers only (payload limit is small, a few KB), with a version key.
- DO route through the same deep-link router used for universal links, notifications and state restoration.
- DO set `webpageURL` when a web equivalent exists so Handoff falls back to Safari.
- UIKit: set `windowScene.userActivity`, handle `scene(_:continue:)`. File URLs: balance security-scoped access.

## 15. Text that works

Principles: accessibility over pixel-perfection; wrap, don't clip; hierarchy via style/weight/color; use system text features.

- DO use text styles (`.font(.headline)`, `.body`, `.caption`...), never fixed point sizes, because they scale with
  Dynamic Type. Variants: `.font(.title2.weight(.semibold))`, `.fontDesign(.rounded)`, `.fontWidth(.condensed)` (iOS 16+).
- Custom fonts: `.font(.custom("Name", size: 17, relativeTo: .body))`; UIKit `UIFontMetrics(forTextStyle:).scaledFont(for:)`
  + `adjustsFontForContentSizeCategory = true`. Keep custom fonts for headings.
- Non-text metrics that should scale: `@ScaledMetric(relativeTo: .body) var iconSize = 24`.
- DO let labels wrap (SwiftUI default; UIKit `numberOfLines = 0`). Use `.lineLimit(2...4)` only with a reason.
  `.minimumScaleFactor` is a last resort for short, fixed-space text.
- DO make screens scrollable, because at AX5 on the smallest iPhone almost everything overflows.
- DO swap layout at accessibility sizes:
```swift
@Environment(\.dynamicTypeSize) private var typeSize
var layout: AnyLayout { typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout()) }
```
- `ViewThatFits` (iOS 16+) to pick the first variant that fits (long label -> short label -> icon only).
- DON'T cap Dynamic Type globally; `.dynamicTypeSize(...DynamicTypeSize.accessibility2)` only on specific
  constrained elements, with justification.
- Text input:
  - `.textContentType(.emailAddress / .username / .password / .newPassword / .oneTimeCode / .postalCode / .telephoneNumber / .fullStreetAddress ...)`
    enables AutoFill and the right keyboard suggestions.
  - Also `.keyboardType`, `.textInputAutocapitalization(.never)`, `.autocorrectionDisabled()` for emails/codes,
    `.submitLabel(.next)` + `@FocusState` to move between fields.
  - Multi-line input: `TextEditor` (the book's "TextEntry" doesn't exist); `TextField(axis: .vertical)` (iOS 16+) for
    growing fields.
  - UIKit edit menu: `textView(_:editMenuForTextIn:suggestedActions:)` to add custom actions.
- Markdown in `Text("**Bold** and [link](https://...)")` works for literals (LocalizedStringKey), not for runtime `String`
  (use `AttributedString(markdown:)`).
- Previews: `#Preview { NoteRow(...).environment(\.dynamicTypeSize, .accessibility5) }`, plus the canvas Dynamic Type
  variants mode. Test smallest iPhone + AX5 + Bold Text.

## 16. SF Symbols

- DO size with font (`.font(.title2)`, `.imageScale(.large)`), not `.frame`, so symbols track Dynamic Type and text
  baseline. UIKit: `UIImage.SymbolConfiguration(textStyle: .body, scale: .large)`.
- DO use `Label("Archive", systemImage: "archivebox")` so the title is available to VoiceOver and to compact
  icon-only contexts.
- Names are stringly typed; a typo yields an empty image with only a console log. Confirm names and minimum OS in the
  SF Symbols app.
- Rendering modes (`.symbolRenderingMode`, iOS 15+): `.monochrome` (default), `.hierarchical` (one color, layered
  opacity; good default for richer icons), `.palette` (via `.foregroundStyle(.white, .blue)`), `.multicolor`.
  Unsupported modes fall back silently.
- Variants: `.symbolVariant(.fill)` / `.circle` / `.slash`; propagates down the hierarchy. Tab bars apply fill
  automatically; don't hardcode `.fill` names in tab items.
- Variable value (iOS 16+): `Image(systemName: "wifi", variableValue: strength)` with 0...1.
- Effects (iOS 17+):
```swift
Image(systemName: "bell")
    .symbolEffect(.bounce, value: notificationCount)      // discrete, fires on change
Image(systemName: "antenna.radiowaves.left.and.right")
    .symbolEffect(.variableColor.iterative, isActive: isSearching)  // indefinite while active
Image(systemName: isMuted ? "speaker.slash" : "speaker.wave.2")
    .contentTransition(.symbolEffect(.replace))           // magic replace when related (iOS 18 default)
```
  iOS 18 added `.wiggle`, `.rotate`, `.breathe`. SF Symbols 7 / iOS 26 add Draw animations (`.drawOn`/`.drawOff`)
  and gradient rendering (`.symbolColorRenderingMode(.gradient)`). Effects respect Reduce Motion automatically.
- Custom symbols: export a template from the SF Symbols app into the asset catalog. Some symbols are restricted to
  Apple features (e.g., FaceTime, iCloud); check usage notes, misuse can fail review.
- Use `square.and.arrow.up` for share, `chevron.forward`/`chevron.backward` (mirror for RTL) rather than left/right.

## 17. Data in and out

Users should own their data: make export and import easy and discoverable.

```swift
import UniformTypeIdentifiers
import CoreTransferable

extension UTType {
    static let recipe = UTType(exportedAs: "com.example.recipe")  // also declare in Info.plist Exported Types
}

struct Recipe: Codable, Transferable {
    var title: String
    var body: String

    static var transferRepresentation: some TransferRepresentation {   // iOS 16+
        CodableRepresentation(contentType: .recipe)            // richest first
        ProxyRepresentation(exporting: \.plainText)            // fallback for any text target
    }
    var plainText: String { "\(title)\n\n\(body)" }
}

ShareLink(item: recipe, preview: SharePreview(recipe.title))
```
- Representation order matters: receivers take the first type they support. Use `FileRepresentation` for large
  payloads (video, archives), `DataRepresentation` for in-memory binary.
- `Transferable` powers `ShareLink`, `.draggable` / `.dropDestination(for:)` (iOS 16+), `PasteButton`, and copy.
- `PasteButton(payloadType: Recipe.self) { recipes in ... }` avoids the "allow paste" prompt.
- Files: `.fileImporter(isPresented:allowedContentTypes:)` and `.fileExporter` (iOS 14+; Transferable-based exporter
  iOS 17+). For imported URLs, wrap access in `startAccessingSecurityScopedResource()` / `stop...`.
- Preview files with `.quickLookPreview($url)` instead of building a viewer (pinch/zoom/share free).
- UIKit: `UIActivityViewController` (the book misnames it).
- DO use the system share sheet; don't build a custom one (unfamiliar, loses AirDrop/extensions).
- DO show progress for long exports; for server-side exports, say how and when results arrive.
- DO explain format choices (CSV for spreadsheets, JSON for backup, PDF for sharing).
- CSV: `TabularData`; PDF: `ImageRenderer` (iOS 16+) or PDFKit; printing: `UIPrintInteractionController`.
- DON'T match imported or migrated records by display text (title, name, label). Two distinct items can share a name,
  and one of them silently vanishes or overwrites the other. Carry a stable identifier through every format version and
  match on it.
- DO unit-test every importer and schema migration with: duplicate labels on distinct IDs, malformed or truncated
  payloads (fail with an error and leave existing data untouched; the same for a cancelled import), and older payloads
  that lack newly added fields (decode them with defaults). Then prove it on a real in-place upgrade (see
  `verification.md`).

## 18. Paywalls and IAP UX

Sell value honestly; make leaving and managing easy.

- DO pick a deliberate "time to paywall": discoverable locked features (Pro badge), post-onboarding paywall after value
  is shown, or usage-based (metered actions/days) with a non-modal "Try Pro" entry. Avoid a paywall at cold launch.
- DO show benefits (what you get) before price, and a clear free vs Pro comparison without belittling free.
- DO show a visible close button from the first frame; hidden or delayed close buttons erode trust (and risk review).
- DO spell out trial timeline: today (free), reminder date, charge date and amount. Hide trial copy once the user
  isn't eligible (`await product.subscription?.isEligibleForIntroOffer`).
- DO provide in-app: Restore Purchases, subscription status/tier/renewal date, manage, offer-code redemption, refund request.

StoreKit 2 views (iOS 17+) cover most of this with correct localized pricing:
```swift
SubscriptionStoreView(groupID: "ABC123") {
    ProPitchView()                                   // your marketing header
}
.subscriptionStoreControlStyle(.prominentPicker)     // also .picker, .buttons, .compactPicker, .pagedPicker, .pagedProminentPicker
.storeButton(.visible, for: .restorePurchases)
.subscriptionStorePolicyDestination(url: termsURL, for: .termsOfService)
.onInAppPurchaseCompletion { product, result in await handle(result) }
```
- Also: `StoreView(ids:)`, `ProductView(id:)` for one-off products; `.subscriptionStatusTask(for: groupID)` to track
  entitlement state.
- Management: `.manageSubscriptionsSheet(isPresented:)` (iOS 15+), `.offerCodeRedemption(isPresented:)` (iOS 16+),
  `.refundRequestSheet(for: transactionID, isPresented:)` (iOS 15+); UIKit/async: `Transaction.beginRefundRequest(for:in:)`
  takes a window scene (signature changed since the book).
- Restore: `try await AppStore.sync()` only on explicit user request (it may prompt for sign-in).
- Gate features on verified `Transaction.currentEntitlements`, listening to `Transaction.updates` from app launch.
- Test with a StoreKit configuration file in Xcode (trial eligibility, renewals, refunds, billing issues).
- DO cover every purchase outcome with StoreKit Testing, not just success: cancelled (`.userCancelled`, no error
  message), pending (Ask to Buy or extra authentication: show "waiting for approval" and unlock later from
  `Transaction.updates`), restored (fresh install, then Restore), and revoked or refunded (`revocationDate` set: remove
  access). Xcode's transaction manager can approve or decline pending requests and issue refunds.
- DO deliver what was bought (unlock, credit a consumable, download content) and persist it before calling
  `transaction.finish()`, and make delivery idempotent keyed by transaction ID: an unfinished transaction is delivered
  again on the next launch, and a crash between delivery and `finish()` must not grant it twice.

## 19. App website, AASA, Open Graph

- AASA file at `https://<domain>/.well-known/apple-app-site-association` (no extension, `application/json`, HTTPS,
  no redirects). Apple's CDN caches it; use `applinks:example.com?mode=developer` during development.
```json
{
  "applinks": { "details": [ { "appIDs": ["TEAMID.com.example.app"],
                               "components": [ { "/": "/recipes/*" }, { "/": "/admin/*", "exclude": true } ] } ] },
  "webcredentials": { "apps": ["TEAMID.com.example.app"] }
}
```
- App: Associated Domains capability with `applinks:` and `webcredentials:` entries; handle with `.onOpenURL`.
- Open Graph tags in static HTML (crawlers don't run JS): `og:title`, `og:description`, `og:image` (absolute URL,
  ~1200x630), `og:url`, `og:site_name`.
- Smart App Banner: `<meta name="apple-itunes-app" content="app-id=123456789, app-argument=https://example.com/recipes/42">`.
- Website mirrors the app's voice; include a press kit (description, unframed screenshots, icon, pricing, contact).
