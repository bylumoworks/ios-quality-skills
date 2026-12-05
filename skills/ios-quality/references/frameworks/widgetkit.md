# WidgetKit (plus Controls and Live Activities, briefly)

Purpose: glanceable, timely app content on the Home Screen, Lock Screen, StandBy, Control Center, and Apple Watch, rendered from timelines.

Min iOS: 14 (widgets). Lock Screen accessory families: 16. Interactive widgets (Button/Toggle + App Intents), `containerBackground`, `AppIntentConfiguration`: 17. Controls, tinted/accented Home Screen modes: 18. Liquid Glass / clear rendering on Home Screen: 26 (no new `WidgetRenderingMode` value; it is still `.fullColor`, `.accented` or `.vibrant`). `systemExtraLargePortrait` on iPhone/iPad: 27. Checked against the iOS 27.2 SDK (Dec 2026).

Apple docs: [WidgetKit](https://developer.apple.com/documentation/widgetkit) · [ActivityKit](https://developer.apple.com/documentation/activitykit) · [HIG: Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets)

## Checklist

- [ ] Widget extension target, SwiftUI only. Shared models/logic in a package; data shared via App Group container (SwiftData/Core Data store, files, or `UserDefaults(suiteName:)`).
- [ ] `TimelineEntry` has `date` plus only the data the view needs (pre-formatted, small).
- [ ] Provider implements placeholder (instant, no I/O), snapshot (fast, realistic sample for the gallery), and timeline. Prefer `AppIntentTimelineProvider` (async) for configurable widgets; `TimelineProvider` for static.
- [ ] Choose a reload policy: `.atEnd`, `.after(date)`, `.never`. Generate several future entries per timeline instead of reloading often.
- [ ] From the app, reload only what changed: `WidgetCenter.shared.reloadTimelines(ofKind:)`; avoid `reloadAllTimelines()`.
- [ ] Every widget view sets `.containerBackground(for: .widget) { ... }` (required on iOS 17+; without it you get a "please adopt containerBackground" placeholder).
- [ ] Declare `supportedFamilies`, `configurationDisplayName`, `description`. Branch layout on `@Environment(\.widgetFamily)`.
- [ ] Interactivity only through `Button(intent:)` and `Toggle(isOn:intent:)`; the intent updates shared data and the widget reloads automatically after `perform()`.
- [ ] Deep links: `.widgetURL(_:)` for the whole widget (the only option for `systemSmall`); `Link` for regions in medium/large.
- [ ] Support rendering modes: read `@Environment(\.widgetRenderingMode)` (`.fullColor`, `.accented`, `.vibrant`); mark key elements `.widgetAccentable()`; for images in accented mode use `.widgetAccentedRenderingMode(...)` (iOS 18).
- [ ] Lock Screen/StandBy: test `accessoryCircular`, `accessoryRectangular`, `accessoryInline` (watchOS also has `accessoryCorner`). Mark private data `.privacySensitive()`.
- [ ] Smart Stack relevance: donate intents, use `RelevantIntentManager` / `TimelineEntryRelevance(score:)`.
- [ ] Start with one family and one genuinely useful datum; add families later. Teach users how to add the widget (TipKit or onboarding).
- [ ] `#Preview(as: .systemSmall) { MyWidget() } timeline: { Entry.sample }` for every family. `.previewContext(WidgetPreviewContext(family:))` (and `PreviewProvider`) are deprecated in Xcode 27 / the iOS 27 SDK; migrate old previews to `#Preview(as:)`.

## Gotchas

- Reload budget is system-managed; Apple's guidance is a frequently viewed widget gets roughly 40-70 refreshes per day (verify). Reloads that do not count against the budget include: the app is in the foreground, the app has an active audio/navigation session, a widget-initiated App Intent ran, system locale/Dynamic Type/accessibility changes.
- Entries spaced closer than ~5 minutes are not guaranteed to render on time. For live counts use `Text(date, style: .timer/.relative)` or `Text(timerInterval:)`, which update without reloads.
- Unsupported views (`List`, `ScrollView`, `TextField`, `UIViewRepresentable`, maps, video) don't render; you get a placeholder. No animations beyond system-driven transitions (`.contentTransition(.numericText())`, `.invalidatableContent()` while an intent runs).
- Widgets have a tight memory limit (folklore ~30 MB; undocumented). Downsample images before putting them in entries; large images silently fail.
- Network requests in `getTimeline` are allowed but time-limited; prefer data the app already wrote to the App Group.
- The widget extension runs `AppDependencyManager` registrations separately; register dependencies in the `WidgetBundle` init too.
- `widgetURL` in small widgets: multiple `Link`s are ignored; only one tap target.
- `systemExtraLarge` is iPad only (and visionOS); offering it on iPhone does nothing.
- `systemExtraLargePortrait` (a tall 4×6 layout; iOS/iPadOS 27, visionOS 26): add it to `supportedFamilies` only behind `#available(iOS 27, *)` and only if you designed a layout that actually uses the extra height.
- Objective-C apps need a small Swift shim to call `WidgetCenter`.
- iOS 26 can render widgets with a clear/glass presentation; avoid baking critical contrast into a custom background (`widgetRenderingMode` is `.fullColor`, `.accented` or `.vibrant`; there is no separate clear/glass value, so test `.accented`).

## Snippet

```swift
struct StreakEntry: TimelineEntry { let date: Date; let streak: Int; let doneToday: Bool }

struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry { .init(date: .now, streak: 7, doneToday: false) }
    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) { completion(placeholder(in: context)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        let s = SharedStore.load()
        let calendar = Calendar.current
        let midnight = calendar.nextDate(after: .now, matching: DateComponents(hour: 0, minute: 0),
                                         matchingPolicy: .nextTime) ?? .now.addingTimeInterval(3600)   // DST-safe
        completion(Timeline(entries: [.init(date: .now, streak: s.streak, doneToday: s.doneToday)], policy: .after(midnight)))
    }
}

struct StreakView: View {
    let entry: StreakEntry
    var body: some View {
        VStack {
            Text("\(entry.streak)").font(.largeTitle.bold()).contentTransition(.numericText())
            Button(intent: MarkDoneIntent()) { Label("Done", systemImage: "checkmark") }
                .disabled(entry.doneToday)
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Streak", provider: StreakProvider()) { StreakView(entry: $0) }
            .configurationDisplayName("Streak")
            .description("Your daily streak.")
            .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}
```

## Controls (iOS 18)

`ControlWidget` in the widget extension: `StaticControlConfiguration(kind:) { ControlWidgetButton(action: SomeIntent()) { Label(...) } }` or `ControlWidgetToggle(isOn:action:)` with a `SetValueIntent`. Appear in Control Center, Lock Screen, Action Button. Reload with `ControlCenter.shared.reloadControls(ofKind:)`. Use `AppIntentControlConfiguration` for configurable controls.

## Live Activities (ActivityKit, iOS 16.1+)

Info.plist `NSSupportsLiveActivities = YES`; UI via `ActivityConfiguration` in the widget extension (Lock Screen + Dynamic Island compact/minimal/expanded). Start with `Activity.request`, update/end locally or via APNs (`apns-push-type: liveactivity`, push-to-start tokens iOS 17.2+). Payload limit 4 KB; activities end after a system time limit (around 8 h active, verify). Always end activities you start.

## Testing/debugging

- Run the widget extension scheme; Xcode sets `_XCWidgetKind`, `_XCWidgetFamily`, `_XCWidgetDefaultView` (timeline/placeholder) environment variables in that scheme to choose what launches.
- Xcode Previews with `#Preview(as:)` + `timeline:` to scrub entries; test every family and rendering mode (the preview canvas has variants for accented/tinted).
- Device: Settings > Developer > WidgetKit Developer Mode disables reload budgets for testing (verify).
- `WidgetCenter.shared.getCurrentConfigurations` to log what is installed.
- Logs: `Logger` in the provider, then Console.app filtered by the extension process (`<Name>Extension`).
