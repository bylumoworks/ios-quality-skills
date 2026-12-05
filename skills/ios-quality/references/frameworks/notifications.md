# Notifications (User Notifications framework)

Purpose: deliver timely local and remote alerts the user actually wants, handle taps, and respect Focus and permission choices.

Min iOS: 10 (UserNotifications). Provisional auth: 12. Interruption levels / relevance score: 15. `setBadgeCount`: 16. Async delegate variants available with current SDKs.

Apple docs: [User Notifications](https://developer.apple.com/documentation/usernotifications) · [HIG: Notifications](https://developer.apple.com/design/human-interface-guidelines/notifications)

## Checklist

- [ ] Set `UNUserNotificationCenter.current().delegate` in `application(_:didFinishLaunchingWithOptions:)` (SwiftUI: via `@UIApplicationDelegateAdaptor`). Setting it later misses the tap that cold-launched the app.
- [ ] Implement `willPresent` and return `[.banner, .list, .sound, .badge]` as appropriate; without it, notifications arriving while the app is foregrounded show nothing.
- [ ] Implement `didReceive response` and route using `response.notification.request.content.userInfo` (and `actionIdentifier`). Always complete (call the handler or return from the async variant), even when parsing fails.
- [ ] Ask for permission in context, after explaining the benefit ("Turn on reminders so you never miss a due date"), never on first launch/onboarding screen one.
- [ ] Consider `.provisional` authorization: no prompt, notifications go quietly to Notification Center with Keep/Turn Off buttons.
- [ ] Check `notificationSettings().authorizationStatus` before showing UI that assumes permission; if `.denied`, offer a button to `UIApplication.openNotificationSettingsURLString`.
- [ ] Set `interruptionLevel`: `.passive` (no sound/wake), `.active` (default), `.timeSensitive` (breaks through Focus; needs the Time Sensitive Notifications capability), `.critical` (needs an Apple-approved entitlement; rare).
- [ ] Set `threadIdentifier` for grouping and `relevanceScore` for summary ordering.
- [ ] Offer in-app notification preferences; request `.providesAppNotificationSettings` and implement `userNotificationCenter(_:openSettingsFor:)` to deep-link there from Settings.
- [ ] Register `UNNotificationCategory` + actions at launch (`setNotificationCategories`) before any notification using that `categoryIdentifier` arrives.
- [ ] Remote: call `registerForRemoteNotifications()` on every launch, send the token to your server, and handle `didFailToRegisterForRemoteNotificationsWithError`.
- [ ] No promotional/marketing pushes without explicit opt-in (App Review guideline 4.5.4).
- [ ] Clear/update badge with `UNUserNotificationCenter.current().setBadgeCount(_:)` (the `applicationIconBadgeNumber` setter is deprecated).

## Gotchas

- Custom payload keys belong outside the `aps` dictionary. Inside `aps`: `alert` {title, subtitle, body}, `sound`, `badge`, `thread-id`, `category`, `interruption-level`, `relevance-score`, `mutable-content`, `content-available`.
- The system prompt appears only once. After denial the only path is Settings, so a premature prompt is effectively permanent.
- Max 64 pending local notification requests per app; extras are silently dropped. Schedule a rolling window.
- `UNTimeIntervalNotificationTrigger` with `repeats: true` requires an interval of at least 60 seconds (crashes otherwise).
- `UNCalendarNotificationTrigger` matches only the components you set: give `hour`+`minute` for daily, add `weekday` for weekly. Setting `year`/`day` with `repeats: true` will not repeat as expected.
- `UNLocationNotificationTrigger` needs When-In-Use location authorization and a `CLCircularRegion`.
- Re-adding a request with the same identifier replaces it: use stable identifiers to update/cancel (`removePendingNotificationRequests(withIdentifiers:)`).
- Background/silent pushes (`content-available: 1`, `apns-push-type: background`, priority 5) need no user permission but are throttled, are not guaranteed, and are not delivered if the user force-quit the app.
- APNs requires the `apns-push-type` header (alert, background, liveactivity, voip, ...); a mismatch causes silent drops.
- Debug builds use the APNs sandbox (development `aps-environment`); TestFlight/App Store builds use production. A device token from one environment fails against the other. (The book suggests Release config to get "real" pushes; what matters is the signing/entitlement environment, not the build configuration.)
- Rich media / decryption / text edits need a Notification Service Extension (`mutable-content: 1`), which has ~30 s to finish. Custom UI needs a Notification Content Extension.
- Swift 6: the delegate methods are not main-actor isolated by the protocol; hop to `@MainActor` before touching UI/navigation state.
- Communication notifications (sender avatar, break through Focus for allowed people) require donating an `INSendMessageIntent` and the Communication Notifications capability.
- Apple Intelligence may summarize notifications (iOS 18.1+); write a clear title/body and avoid relying on exact wording.

## Snippet

```swift
@MainActor
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    var onOpen: (String) -> Void = { _ in }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        guard let id = response.notification.request.content.userInfo["itemID"] as? String else { return }
        await MainActor.run { onOpen(id) }
    }
}

func scheduleReminder(id: String, title: String, at date: Date) async throws {
    let center = UNUserNotificationCenter.current()
    guard try await center.requestAuthorization(options: [.alert, .sound, .badge]) else { return }
    let content = UNMutableNotificationContent()
    content.title = title
    content.userInfo = ["itemID": id]
    content.interruptionLevel = .timeSensitive // only with the capability
    let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
    try await center.add(UNNotificationRequest(identifier: "reminder-\(id)", content: content, trigger: trigger))
}
```

## Testing/debugging

- Simulator push without a server:
  ```sh
  xcrun simctl push booted com.example.MyApp payload.json
  ```
  or put `"Simulator Target Bundle": "com.example.MyApp"` at the top level of a `.apns` file and run `xcrun simctl push booted payload.apns`, or drag the `.apns` file onto the Simulator window.
  ```json
  { "Simulator Target Bundle": "com.example.MyApp",
    "aps": { "alert": { "title": "Order shipped", "body": "Arrives Tuesday" },
             "sound": "default", "badge": 1, "interruption-level": "time-sensitive" },
    "itemID": "A123" }
  ```
- Simulators on Apple silicon Macs can receive real sandbox APNs pushes with a real device token (Xcode 14+ / macOS 13+).
- Xcode 15+ has a Push Notifications Console (via the developer portal, icloud.developer.apple.com/dashboard / "Push Notifications Console") to send to a token with chosen headers (verify URL).
- Reset the permission prompt: `simctl privacy` has no notifications service. Uninstall the app (`xcrun simctl uninstall booted com.example.MyApp`) or `xcrun simctl erase <udid>` (device must be shut down). On a physical device, deleting the app resets it (the OS may remember for a while; verify).
- `simctl push` payloads must be 4096 bytes or less and only regular app pushes are supported (no VoIP/complication/File Provider).
- Test cold-launch tap: kill the app, push, tap the banner; set a breakpoint with Edit Scheme > Run > Info > "Wait for the executable to be launched".
- Check Focus behavior: enable a Focus in the simulator/device and send passive/active/time-sensitive payloads.
- `getPendingNotificationRequests()` to dump what is scheduled.
