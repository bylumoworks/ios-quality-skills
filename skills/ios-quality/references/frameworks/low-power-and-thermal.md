# Low Power Mode and Thermal State

Purpose: cut optional work when the user has asked to save battery or the device is hot.
Min iOS: `isLowPowerModeEnabled` 9; `thermalState` 11.

Apple docs: [ProcessInfo](https://developer.apple.com/documentation/foundation/processinfo) · [UIKit](https://developer.apple.com/documentation/uikit)

## Checklist

- [ ] Read `ProcessInfo.processInfo.isLowPowerModeEnabled` **and** observe `.NSProcessInfoPowerStateDidChange`; never read it once at launch.
- [ ] Read `ProcessInfo.processInfo.thermalState` (`.nominal`, `.fair`, `.serious`, `.critical`) and observe `ProcessInfo.thermalStateDidChangeNotification`.
- [ ] Centralize both in one `@MainActor @Observable` object injected into the environment; UIKit can read the same object.
- [ ] In Low Power Mode: drop decorative animations, particle/parallax effects, autoplaying video, prefetching, background refresh and non-urgent sync/backup/upload, high-frequency location.
- [ ] Prefer cached data over fresh network fetches when the user is not waiting for it.
- [ ] Replace heavy custom blur stacks with opaque colors (system materials already adapt).
- [ ] At `.serious`: lower frame rate, resolution, ML/camera workloads. At `.critical`: stop non-essential work immediately.
- [ ] Never block a user-initiated action because of LPM; only defer optional work.
- [ ] iOS 27: also honor the `systemPrefersReducedResourceUsage` trait (UIKit `traitCollection`, or `UIApplication.systemPrefersReducedResourceUsage` outside a trait environment): lower frame rates, effects and cache sizes when it is set.

## Gotchas

- iOS turns Low Power Mode off automatically when charging passes 80%, and users toggle it in Control Center, so state changes while you run.
- Notifications arrive on an arbitrary thread; hop to the main actor before mutating UI state.
- The system already throttles you in LPM: ProMotion is capped at 60 Hz, background app refresh and some `BGTask`s are deferred, discretionary URLSession transfers wait. Don't fight it (e.g. by converting background work to foreground).
- There is no SwiftUI environment value for LPM; build your own.
- Thermal state is a device-wide signal you can contribute to: if your app is the cause (camera + ML + 120 Hz rendering), back off, or the system will throttle you hard.
- Respect Reduce Motion too; it's a separate setting from LPM but leads to similar UI choices.
- The book's LLDB trick for sudden termination calls a private selector; acceptable only in a debugger session, never in shipped code.

## Snippet

```swift
import Foundation
import Observation

@MainActor @Observable
final class PowerMonitor {
    private(set) var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    private(set) var thermal = ProcessInfo.processInfo.thermalState
    var shouldReduceWork: Bool { isLowPower || thermal == .serious || thermal == .critical }

    init() {
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: .NSProcessInfoPowerStateDidChange) {
                self?.isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        }
        Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: ProcessInfo.thermalStateDidChangeNotification) {
                self?.thermal = ProcessInfo.processInfo.thermalState
            }
        }
    }
}

// Usage
struct HeroView: View {
    @Environment(PowerMonitor.self) private var power
    var body: some View {
        AnimatedBackground().opacity(power.shouldReduceWork ? 0 : 1)
    }
}
```

Note: these tasks live as long as the monitor; create one app-wide instance. Under Swift 6 strict concurrency, iterating the notification sequence from a `@MainActor` task is fine because the `Notification` value isn't used; if the compiler complains on your SDK, use `NotificationCenter.addObserver(forName:object:queue: .main)` with `MainActor.assumeIsolated` (verify).

## Testing/debugging

- Toggle Low Power Mode in Control Center / Settings → Battery on device. Simulator: no toggle (verify for Xcode 27); inject a fake monitor in previews and tests.
- Thermal: Xcode → Devices and Simulators → select device → Device Conditions → Thermal State (fair/serious/critical) on a connected real device.
- Measure the payoff with Instruments (Energy Log / Power Profiler) and Xcode Organizer energy reports.
- Network Link Conditioner (Device Conditions too) to check cached-data paths.
