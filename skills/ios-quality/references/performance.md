# Performance: measure first, then fix (checked against Xcode 27.2, iOS 27.2 SDK, Dec 2026)

> If Apple's `xctrace` skill is installed (Xcode 27: `xcrun agent skills export`), prefer it for running `xctrace` and reading traces and hangs; this file keeps the measure-first loop, signposts, launch, memory, MetricKit and evidence tiers.
> If Apple's `swiftui-specialist` skill is installed, prefer it for SwiftUI update fixes; this file keeps how to measure them.

A performance claim needs a number from a named tool, a named build and a named device. This file gives the recipes: command-line Instruments (`xctrace`), signposts around a user flow, hangs and hitches, SwiftUI update diagnosis, launch and memory, and field data from MetricKit. Commands and API names were checked against `xcrun xctrace help`, `xcrun xctrace list templates/instruments`, the XCTest headers and the MetricKit and os interfaces in the 27.2 SDK; anything marked **verify** was not confirmed there. Coding rules for fast screens (lazy stacks, downsampling, main-actor work) live in `ux-patterns.md` section 3; this file is about evidence.

Apple docs: [Instruments](https://developer.apple.com/documentation/xcode/instruments) · [Improving app responsiveness](https://developer.apple.com/documentation/xcode/improving-app-responsiveness) · [MetricKit](https://developer.apple.com/documentation/metrickit) · [OSSignposter](https://developer.apple.com/documentation/os/ossignposter)

## Contents
1. Review checklist
2. Measure before fixing: the loop
3. `xctrace` recipes
4. Signposts around a user flow
5. Hangs and hitches
6. SwiftUI view updates
7. Launch time
8. Memory: leaks, memgraphs, growth
9. Field data: MetricKit and Organizer
10. Evidence tiers for performance claims

---

## 1. Review checklist

- [ ] The complaint is written as a measurable result ("opening a 2,000-item list hangs ~600 ms on iPhone 12, Release build"), not "feels slow".
- [ ] A baseline was recorded **before** any change, with the same build configuration, device, data set and steps.
- [ ] Profiling used a Release (or Profile-scheme) build. Debug builds and attached debuggers distort timings.
- [ ] The user flow under test is wrapped in signposts, so before/after compare the same interval.
- [ ] Hangs were triaged from a trace that has both Hangs and Time Profiler data; the hot frames are named in the report.
- [ ] SwiftUI issues were diagnosed with the SwiftUI instrument or `_printChanges()` in Debug only; no diagnostic calls remain in shipping code.
- [ ] Launch was measured cold, more than once, with `XCTApplicationLaunchMetric` or the App Launch template.
- [ ] Memory growth was checked by repeating a flow (open/close 10 times) and comparing memgraphs or Allocations generations.
- [ ] Field data (MetricKit, Organizer) is used to pick what to fix and to confirm it improved after release, not as the only evidence for a fix.
- [ ] The report states the tier of every number (simulator, device, field) as in section 10.

## 2. Measure before fixing: the loop

1. **Reproduce** on the slowest supported device you have, Release configuration, realistic data (seed the same fixture every time).
2. **Mark** the flow with signposts (section 4) so the interval has a name and a start and end.
3. **Record** a baseline trace or an XCTest metric run (5+ iterations; look at the spread, not one number).
4. **Find** the cause in the trace: main-thread stacks during the hang, body updates per frame, allocations per iteration.
5. **Change one thing**, record again with the same steps, and compare the same interval.
6. **Keep** a regression guard where possible: an XCTest `measure` test with a baseline, or a signpost metric watched in MetricKit.

- DON'T "optimize" code that the trace doesn't show as hot. Moving work off the main actor, adding caches or switching to UIKit without a measured cause adds risk for no proven gain.
- DON'T compare numbers from different devices, OS versions, build configurations or data sets.
- The simulator runs on the Mac's CPU and GPU. It is fine for finding hot spots and counting body updates, and wrong for absolute timings, thermal behavior, launch time and memory limits.

## 3. `xctrace` recipes

`xctrace` records and reads Instruments traces from the command line. For reading traces (toc → tracks → call trees, symbolication, hang triage) use Apple's `xctrace` skill or `xcrun xctrace help` / `man xctrace`; template and instrument names change between Xcode versions, so list them first (`xcrun xctrace list templates`, `list instruments`, `list devices`).

The minimum for a before/after claim:
```sh
# Record the flow on a device (Time Profiler + Hangs), short and named
xcrun xctrace record --template 'Time Profiler' --instrument 'Hangs' \
  --device <UDID> --attach MyApp --time-limit 30s --output traces/scroll-before.trace
# Launch: --template 'App Launch' … --launch -- /path/to/MyApp.app   SwiftUI: --template 'SwiftUI' --instrument 'Points of Interest'

# Summarize hangs with the main thread's work; attach this to the bug
xcrun xctrace triage traces/scroll-before.trace --style hangs --limit 5 --format markdown
```
- `--append-run --run-name after-fix` records the second run into the same file, so before and after sit side by side.
- `--time-limit` keeps traces small and comparable; keep your signposts (section 4) in the recording so the interval has a name.
- Record on a device for numbers you will report. Use the simulator for "which function is hot".

## 4. Signposts around a user flow

Signposts give a flow a name in Instruments (Points of Interest / os_signpost tracks), in XCTest metrics and in MetricKit.

```swift
import os

enum Perf {
    static let signposter = OSSignposter(subsystem: "com.example.app", category: .pointsOfInterest)
}

@MainActor
func openLibrary() async {
    let state = Perf.signposter.beginInterval("Open library")
    defer { Perf.signposter.endInterval("Open library", state) }
    let items = await repository.loadAll()
    model.items = items
}

// Synchronous work: the closure form begins and ends for you
let sorted = Perf.signposter.withIntervalSignpost("Sort library") { items.sorted(using: order) }

// A point in time, e.g. first row rendered
Perf.signposter.emitEvent("First row visible")
```
- Use `.pointsOfInterest` as the category for flows you want on the Points of Interest track; use your own category for finer detail.
- When the same interval can overlap with itself (two downloads), pass an ID: `let id = Perf.signposter.makeSignpostID()` and `beginInterval("Download", id: id)`.
- Interval names are `StaticString`. Put variable data in the message (`"\(count) items"`), and use `privacy:` for anything user-specific.
- Signposts are cheap when nobody is recording; keep them in shipping code for the flows you care about.
- XCTest can measure the same interval: `measure(metrics: [XCTOSSignpostMetric(subsystem: "com.example.app", category: "PointsOfInterest", name: "Open library")]) { … }`. The `.pointsOfInterest` category is the string `"PointsOfInterest"`.
- In SwiftUI on iOS 27, `task(name:executorPreference:priority:)` names a task so it shows in Instruments' Swift task tracks (see `whats-new-ios27.md`).

## 5. Hangs and hitches

- A **hang** is the main thread not responding to input for a noticeable time (Instruments flags ~250 ms and up; **verify** thresholds in your Xcode). Cause: synchronous work on the main thread (I/O, decoding, large sorts, locks, waiting on a semaphore).
- A **hitch** is a frame delivered late during scrolling or animation (budget ~16.7 ms at 60 Hz, ~8.3 ms at 120 Hz). Cause: too much work per frame (layout, body updates, image decoding, offscreen rendering).

Reading a hang (detail, including busy vs blocked hangs: Apple's `xctrace` skill):
1. Record Time Profiler + Hangs (section 3), reproduce, stop.
2. `xctrace triage`, or look at the main thread's heaviest stack *inside* the hang interval.
3. Name the frame you own (your module) closest to the top. That is the change site, not the system frame above it.
4. Fix: move the work off the main actor (actor, `Task.detached`, `@concurrent` where the toolchain allows; see `ux-patterns.md` section 3), do less of it, or do it ahead of time. Then record again.

Reading hitches:
1. Animation Hitches template (or Hitches instrument) while scrolling the real screen.
2. For each hitch, check whether the commit (your process) or the render server was late. A late commit means your code did too much in that frame; check Time Profiler and SwiftUI tracks for that frame.
3. Regression test: `measure(metrics: [XCTHitchMetric(application: app)]) { app.swipeUp(velocity: .fast) }` (iOS 26+), or `XCTOSSignpostMetric.scrollingAndDecelerationMetric` for older deployment targets.

DON'T
- Hide a hang behind a spinner. A spinner on a blocked main thread doesn't animate.
- Treat "no hang in the simulator" as proof; device CPUs and storage are slower.

## 6. SwiftUI view updates

Too many body evaluations, or one slow body, shows up as hitches.

Debug-only print of why a body ran:
```swift
var body: some View {
    #if DEBUG
    let _ = Self._printChanges()     // logs which dynamic properties changed, e.g. "ItemRow: @self, _model changed."
    #endif
    content
}
```
- `_printChanges()` is an underscored debugging API (iOS 15+); `_logChanges()` (iOS 17.1+) sends the same information to the unified log. Never ship either; wrap them in `#if DEBUG` and remove before review.
- `@self changed` means the parent re-created the view with different inputs; `_property changed` names the state that triggered it. A row that logs on every keystroke elsewhere is reading too much.

The SwiftUI template/instrument shows body updates, their cause and duration, and the hitches and hangs they produce. Use it on a device for anything you'll report.

Usual fixes (rules and examples: Apple's `swiftui-specialist`), each confirmed by a new trace: narrow what a view reads (pass the row its item, not the store); move sorting/filtering/formatting out of `body`; stable `ForEach` identities; split large bodies into subviews; no `GeometryReader` or preference round trips in every row.

## 7. Launch time

- Cold launch is the number users feel. Measure it on a Release build, on the oldest supported device, with the app not in memory (reboot or wait; a just-killed app may still be warm in caches).
- XCTest, repeatable and comparable across commits:
  ```swift
  func testLaunchPerformance() {
      measure(metrics: [XCTApplicationLaunchMetric()]) { XCUIApplication().launch() }
  }
  ```
  `XCTApplicationLaunchMetric(waitUntilResponsive: true)` measures until the app is responsive rather than until first frame.
- App Launch template (section 3) shows the phases: process creation, dyld, static initializers, `main`, first frame, and what the main thread did in each.
- Field data: Organizer's Launch Time and MetricKit launch histograms (section 9). Prewarming means in-app timestamps from process start are unreliable; prefer these sources.
- What to fix first is in `ux-patterns.md` section 3 (keep `init`/delegate callbacks minimal, defer work to after first frame, avoid static initializers).

## 8. Memory: leaks, memgraphs, growth

- **Memory graph debugger** (Xcode debug bar): shows live objects and reference cycles; File > Export Memory Graph saves a `.memgraph`.
- Command line (the simulator app is a Mac process, so these tools attach to it; for a device, export the memgraph from Xcode first):
  ```sh
  leaks MyApp --outputGraph=traces/before.memgraph     # by process name or pid
  leaks traces/after.memgraph --diffFrom=traces/before.memgraph   # only leaks that are new
  heap traces/after.memgraph                           # counts by class
  vmmap -summary traces/after.memgraph                 # footprint by region
  ```
- **Growth test**: repeat a flow (open and close a detail screen 10 times), then compare. Allocations template "Mark Generation" between repetitions; anything that grows each generation and never comes back is abandoned memory even if `leaks` reports nothing.
- XCTest guard: `measure(metrics: [XCTMemoryMetric(application: app)]) { … }` around the repeated flow.
- Typical causes: closures capturing `self` strongly in stored callbacks, timers, `NotificationCenter` block observers kept forever, delegates declared strong, caches without limits (`NSCache` with `countLimit`/`totalCostLimit`), full-size decoded images (see downsampling in `ux-patterns.md`).
- Memory limits and jetsam happen on devices. The simulator has no realistic memory ceiling; a footprint check there is directional only. Xcode 27.2's device tools can simulate memory pressure (see `whats-new-ios27.md`, **verify** where it lives in your Xcode).

## 9. Field data: MetricKit and Organizer

On iOS 27, MetricKit has a Swift API: `MetricManager` delivers `MetricReport` and `DiagnosticReport` values through async sequences. Both report types are `Codable`, so you can upload them as JSON.

```swift
import MetricKit

@available(iOS 27.0, *)
final class MetricsCollector {
    private let manager = MetricManager()

    func start() {
        Task.detached { [manager] in
            for await report in manager.metricReports { await Uploader.send(report) }
        }
        Task.detached { [manager] in
            for await report in manager.diagnosticReports { await Uploader.send(report) }
        }
    }
}
```
- Start collection early (app launch) and keep the manager alive for the app's lifetime.
- Diagnostic reports include hang, crash, CPU-exception, disk-write-exception, memory-exception and launch diagnostics with call stack trees. Symbolicate with your dSYMs.
- `MetricManager.logHandle(category:)` gives an `OSLog` for signposts that MetricKit aggregates into reports (iOS 27); `init(enabledStateReportingDomains:)` adds app-state reporting via the StateReporting framework (**verify** usage).
- Deployment targets below iOS 27: keep `MXMetricManager` with an `MXMetricManagerSubscriber` (daily `MXMetricPayload` / `MXDiagnosticPayload`). The SDK marks it for future deprecation, not deprecated yet. Rebuild with the 27 SDK: hitch types changed (`HitchTimeMetric` uses `HitchTimeRatio`; `ScrollHitchTimeMetric` was removed from Swift).
- **Organizer** (Xcode > Window > Organizer): Launch Time, Hangs, Hitches (replaces Scrolling in Xcode 27), Memory, Disk Writes, Battery, Storage, per version and device class, from users who share analytics. Use it to pick the worst flow, and to confirm a release improved it.
- Field data arrives a day or more after use and needs real users on the new version. It cannot verify a fix before release.

## 10. Evidence tiers for performance claims

Map each number to the tier in `verification.md` section 7.

| Evidence | Tier | Good for | Not proof of |
|---|---|---|---|
| Reading code ("this sorts in `body`") | Static review | A hypothesis to measure | That it is slow, or that the change made it faster |
| XCTest `measure` on the simulator | Unit/UI test, simulator | Relative change between commits on the same Mac | Device timings, thermal state, memory limits |
| Instruments/`xctrace` on the simulator | Simulator | Which code is hot; body-update counts; leak *existence* | Absolute ms, launch time, jetsam |
| Instruments/`xctrace` or XCTest metrics on a device, Release build | Physical device | Hang and hitch durations, launch time, footprint, the before/after claim | How the whole user base experiences it |
| MetricKit / Organizer | Field (after release) | Real-world distribution by device and version; regressions you didn't reproduce | Cause (you still need a trace) or pre-release verification |

Report shape: flow name (signpost), device and OS, build configuration, data set, iterations, before and after with the spread (for example "Open library: 820 ms ±40 → 310 ms ±25, iPhone 12, iOS 27.2, Release, 2,000 items, 10 runs"), plus the trace paths. If you only have simulator or static evidence, say so and don't state an improvement in milliseconds.
