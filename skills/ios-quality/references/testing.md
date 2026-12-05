# Testing (checked against Xcode 27.2, iOS 27.2 SDK, Swift 6.4, Dec 2026)

> If Apple's `modernize-tests` skill is installed (Xcode 27: `xcrun agent skills export`), prefer it for converting XCTest to Swift Testing and modernizing existing Swift Testing code; this file keeps what goes where, async/race tests, UI-test and flaky-test hygiene, accessibility audits, StoreKit testing and command-line runs.
> If Apple's `app-intents-whats-new-27` skill is installed, prefer it for `AppIntentsTesting`.

Tests are how a fix becomes a claim you can defend. This file covers which framework owns which kind of test, the Swift Testing features that matter for app code, async and race tests, UI tests that don't flake, and StoreKit tests. API names were checked against the Testing, XCTest, XCUIAutomation and StoreKitTest interfaces that ship with Xcode 27.2; anything marked **verify** was not confirmed there. Pair with `verification.md` (evidence tiers, reporting) and `performance.md` (measuring).

Apple docs: [Swift Testing](https://developer.apple.com/documentation/testing) · [XCTest](https://developer.apple.com/documentation/xctest) · [StoreKit Test](https://developer.apple.com/documentation/storekittest)

Start with the review checklist; open other sections only when a checklist item or the task points there (search for the heading).

## Contents
1. Review checklist
2. What goes where
3. Swift Testing essentials
4. Parameterized tests
5. Traits
6. Async code: confirmations and late responses
7. Reproduce the bug as a failing test first
8. UI tests: launch arguments, dedicated simulators, audits
9. Flaky-test hygiene
10. Migrating from XCTest: where to stop
11. StoreKit Testing in tests
12. Running tests from the command line

---

## 1. Review checklist

- [ ] Every bug fix lands with a test that failed before the fix and passes after it (or a written reason why one is impossible).
- [ ] Logic tests (parsing, formatting, state machines, migrations, race guards) are Swift Testing `@Test` functions, not UI tests.
- [ ] Values that vary by input (locales, Dynamic Type sizes, edge-case strings) are one parameterized test, not copy-pasted tests.
- [ ] `#require` guards preconditions whose failure makes the rest of the test meaningless; `#expect` checks everything else.
- [ ] Async callbacks are checked with `confirmation` (Swift Testing) or `fulfillment(of:timeout:)` (XCTest), never with sleeps.
- [ ] Search, autocomplete, pagination and "load on selection" have a test where an older response arrives *after* a newer one.
- [ ] UI tests launch with explicit launch arguments/environment that select fixtures, disable animations where the app allows it, and reset state.
- [ ] UI tests use accessibility identifiers or labels, wait with `waitForExistence(timeout:)`, and never `sleep`.
- [ ] At least one UI test per main screen calls `performAccessibilityAudit()`.
- [ ] Shared mutable state (singletons, `UserDefaults.standard`, files on disk) is either injected per test or the suite is `.serialized`.
- [ ] Purchase code is tested with a StoreKit configuration file and `SKTestSession`, including cancel, pending, refund and failure.
- [ ] CI runs with test timeouts enabled and records a result bundle.

## 2. What goes where

| Kind of check | Framework | Why |
|---|---|---|
| Pure logic, view models, formatters, reducers, migrations, importers | Swift Testing (`import Testing`) | Fast, parallel by default, parameterized, good failure messages from `#expect` |
| Async logic, callbacks, race guards | Swift Testing with `confirmation` and injected fakes | Deterministic when you control the timing; no UI needed |
| Real UI flows: navigation, sheets, focus, routing from links | XCUITest (`XCUIApplication`, XCTest) | Swift Testing cannot drive UI |
| Accessibility audit of a running screen | XCUITest `performAccessibilityAudit()` | Needs a running app |
| Performance metrics (launch, hitches, memory, signposts) | XCTest `measure(metrics:)` | Metrics APIs exist only in XCTest |
| VoiceOver speech order (Xcode 27) | XCUITest `XCUIDevice.voiceOverService` (see `whats-new-ios27.md`) | Drives the real screen reader |
| App Intents run through system paths (Xcode 27) | `AppIntentsTesting` (usage: Apple's `app-intents-whats-new-27`) | Runs intents without UI automation |
| Purchases | Either, with `SKTestSession` | Local, fake transactions |

Rule: test the decision in a unit test, and test that the UI shows the decision in one UI test. Don't write ten UI tests for what one parameterized unit test proves.

## 3. Swift Testing essentials

```swift
import Testing
@testable import MyApp

@Suite("Price formatting")
struct PriceFormatterTests {
    let formatter = PriceFormatter()          // a fresh instance per test: no shared state

    @Test func formatsWholeAmountsWithoutDecimals() {
        #expect(formatter.string(cents: 500, currency: "USD") == "$5")
    }

    @Test func parsesUserInput() throws {
        let cents = try #require(formatter.cents(from: "4.99"))   // stops the test if nil
        #expect(cents == 499)
    }

    @Test func rejectsGarbage() {
        #expect(throws: PriceError.self) { try formatter.strictCents(from: "abc") }
    }
}
```
- DO use a `struct` suite with stored properties set in `init`, because Swift Testing creates a new instance for every test, so state can't leak between tests. Use `deinit` on a class/actor suite only when you need teardown.
- DO prefer `#expect(a == b)` over custom messages: the macro prints both sides.
- DO use `#require` for "can't continue" conditions (unwrapping, array count before indexing). It throws, so the test must be `throws`.
- DON'T assert inside loops without context; use a parameterized test so each case reports separately.
- `Issue.record("…")` records a failure without a condition; Swift 6.3 added a `severity:` argument for warnings.
- `withKnownIssue { … }` marks a known failure without disabling the test; pass `isIntermittent: true` for flaky ones you are tracking, and remove it when fixed.

## 4. Parameterized tests

One test, many inputs; each argument shows up as its own case in the results and can be re-run on its own.

```swift
import SwiftUI

@Test("Row switches to vertical layout at accessibility sizes",
      arguments: [DynamicTypeSize.large, .xxxLarge, .accessibility1, .accessibility5])
func rowAxis(size: DynamicTypeSize) {
    let axis = OrderRowLayout.axis(for: size)      // keep the decision in a testable function
    #expect(axis == (size.isAccessibilitySize ? .vertical : .horizontal))
}

@Test(arguments: zip(["en_US", "de_DE", "ja_JP"], ["$1,234.50", "1.234,50 $", "$1,234.50"]))
func currency(localeID: String, expected: String) {
    let text = 1234.5.formatted(.currency(code: "USD").locale(Locale(identifier: localeID)))
    #expect(text == expected)          // fill in expected values from a real run, then freeze them
}
```
- Two argument collections without `zip` run every combination (a cartesian product). Use `zip` when inputs and expected values are paired.
- Arguments must be `Sendable`. For readable names in results, conform the argument type to `CustomTestStringConvertible`.
- Good candidates: Dynamic Type sizes, locales and calendars, time zones (DST boundaries), right-to-left vs left-to-right, empty/one/many collections, very long and emoji strings, old and new payload versions.
- Formatted output can change between OS releases (spacing characters, symbols). Compare against values produced on the target OS, or test structure (contains the amount, contains the currency) rather than exact strings when the exact form isn't your decision.

## 5. Traits

```swift
extension Tag {
    @Tag static var network: Self
    @Tag static var persistence: Self
}

@Suite(.serialized, .tags(.persistence))
struct StoreTests {
    @Test(.timeLimit(.minutes(1))) func importsLargeArchive() async throws { /* … */ }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["CI"] == nil, "Needs a local server"))
    func talksToLocalServer() async throws { /* … */ }

    @Test(.disabled("Waiting on fix"), .bug("https://example.com/issues/123"))
    func knownBroken() { }
}
```
- `.timeLimit` takes minutes only (`.minutes(_:)`; seconds are marked unavailable). It is a ceiling for hangs, not a performance assertion.
- `.serialized` runs the suite's tests one at a time (and parameterized cases in order). Use it for tests that share a file, a database or a singleton; prefer fixing the sharing.
- Tags let you run or filter groups (test plans, the test navigator). Keep a small, stable set (network, persistence, slow, ui-logic).
- `.enabled(if:)` / `.disabled(if:)` skip with a reason instead of commenting tests out. Inside a running test, `try Test.cancel("reason")` (Swift 6.3) stops it as skipped.

## 6. Async code: confirmations and late responses

**Callbacks and events.** `confirmation` checks that something happened a given number of times before the closure returns.
```swift
@Test func savingPostsOneNotification() async {
    let store = NoteStore()
    await confirmation("didSave posted", expectedCount: 1) { didSave in
        store.onSave = { didSave() }
        await store.save(Note(title: "A"))
    }
}
```
- The event must happen *inside* the closure. If your API fires later on another task, await it there (bridge the callback with a continuation or an `AsyncStream`), or the confirmation fails as "0 times".
- `expectedCount: 0` asserts that something never happens; a range (`1...3`) allows bounded repeats.

**Late and out-of-order responses.** The classic bug: the user types "ca", then "cat"; the "ca" request finishes last and overwrites the "cat" results. Test it by controlling when each fake response resolves.
```swift
actor ControlledSearch: SearchService {
    private var pending: [String: CheckedContinuation<[String], Never>] = [:]
    func search(_ query: String) async -> [String] {
        await withCheckedContinuation { pending[query] = $0 }
    }
    func resolve(_ query: String, with results: [String]) {
        pending.removeValue(forKey: query)?.resume(returning: results)
    }
    func isWaiting(for queries: [String]) -> Bool { queries.allSatisfy { pending[$0] != nil } }
}

@MainActor @Test func olderResponseCannotOverwriteNewerQuery() async throws {
    let service = ControlledSearch()
    let model = SearchModel(service: service)
    model.query = "ca";  let first = Task { await model.runSearch() }
    model.query = "cat"; let second = Task { await model.runSearch() }
    while await !service.isWaiting(for: ["ca", "cat"]) { await Task.yield() }

    await service.resolve("cat", with: ["cat"])
    await second.value
    await service.resolve("ca", with: ["cab", "car"])   // the stale one arrives last
    await first.value
    #expect(model.results == ["cat"])
}
```
- DO inject the service (protocol or closure) so the test decides the order. Real network timing never reproduces the race reliably.
- DO assert the guard at the write (generation counter, query comparison or task cancellation in the model), which is where `ux-patterns.md` asks for it.
- Cover the same shape for: pagination (page 2 arriving after a refresh), selection-driven loads (detail for item A arriving after the user picked B), and double taps (two saves in flight).
- XCTest equivalent: `XCTestExpectation` plus `await fulfillment(of: [exp], timeout: 2)`. Never call the synchronous `wait(for:)` from an async test.

## 7. Reproduce the bug as a failing test first

1. Write the observable result as a test name: `deletingMiddleItemThenUndoRestoresSamePosition`.
2. Run it against the current code and **see it fail for the reported reason**. A test that passes before the fix proves nothing about the fix.
3. Fix the code with the smallest change. Run the test; run the neighbouring suite.
4. If the bug can't be reproduced in a unit test (layout, system delivery, hardware), say so and name the tier that does reproduce it (`verification.md` section 7): a UI test, a simulator pass or a device pass.
- DON'T loosen an existing assertion to make the suite green; that hides a regression.
- DO keep the test even if the fix looks obvious. It is the regression guard.

## 8. UI tests: launch arguments, dedicated simulators, audits

**Launch the app into a known state.**
```swift
import XCTest

final class CheckoutUITests: XCTestCase {
    @MainActor
    func testCheckoutShowsTotal() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITests", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchEnvironment["FIXTURE"] = "cart-with-two-items"
        app.launch()

        let total = app.staticTexts["checkout.total"]          // accessibilityIdentifier
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        try app.performAccessibilityAudit()
    }
}
```
- In the app, read the flags once at startup (`ProcessInfo.processInfo.arguments.contains("-UITests")`, `environment["FIXTURE"]`) and switch to an in-memory store, a stub network layer and fixed dates. Keep that code out of Release builds (`#if DEBUG`) so fixtures can't ship.
- `-Key value` arguments override `UserDefaults` for that launch only. Useful for feature flags and onboarding-already-seen.
- Set `accessibilityIdentifier` on elements tests need; don't query by visible text that localization changes. Identifiers are not read by VoiceOver.
- Use `waitForExistence(timeout:)` / `waitForNonExistence(timeout:)` for anything that appears after work; check the Bool.
- Permissions: `app.resetAuthorizationStatus(for: .photos)` (and other `XCUIProtectedResource` values) resets an alert between runs; `xcrun simctl privacy <udid> grant photos <bundle id>` pre-grants one.
- Appearance: `XCUIDevice.shared.appearance = .dark` to cover dark mode in a UI test.

**Dedicated simulators.** Tests that share the simulator you use by hand inherit its permissions, keyboard settings, iCloud account and leftover data.
```sh
UDID=$(xcrun simctl create "UITest iPhone" "iPhone 17")      # device type name: see `xcrun simctl list devicetypes`
xcrun simctl boot "$UDID"
xcrun simctl status_bar "$UDID" override --time 9:41          # stable screenshots
xcodebuild test -scheme MyApp -destination "id=$UDID" -resultBundlePath build/UITests.xcresult
xcrun simctl erase "$UDID"                                   # clean slate for the next run (shut it down first)
```
- One simulator per parallel CI job. Erase between suites that depend on first-launch state.
- Large text: `xcrun simctl ui <udid> content_size accessibility-extra-extra-extra-large`; also `appearance dark` and `increase_contrast enabled`. Run the audit under those settings too.

**Accessibility audit.** `performAccessibilityAudit(for:_:)` is on `XCUIApplication` (iOS 17+). It checks the current screen for contrast, element detection, hit regions, missing descriptions, Dynamic Type support, clipped text, traits, actions and parent/child issues. Run it on each main screen and after opening sheets.
```swift
try app.performAccessibilityAudit(for: [.dynamicType, .textClipped, .sufficientElementDescription]) { issue in
    // Return true to ignore a specific, documented false positive; false to report it.
    issue.auditType == .contrast && issue.element?.identifier == "brand.logo"
}
```
- DON'T blanket-ignore categories to get green; every ignored issue needs a reason in a comment.
- A clean audit is simulator-tier evidence. It does not prove VoiceOver order or speech (see `accessibility.md` section 13 and `verification.md` section 7).

## 9. Flaky-test hygiene

- DON'T `sleep`, `Thread.sleep` or `Task.sleep` to "wait for" work, because the time that's enough locally isn't enough on CI. Wait on the condition: `waitForExistence`, a confirmation, `fulfillment(of:timeout:)`, or an awaited value.
- DO give each wait a timeout sized to the slowest CI machine (seconds, not minutes), and a failure message.
- DO turn on timeouts so a hang fails one test instead of stalling the run: `-test-timeouts-enabled YES` with `-default-test-execution-time-allowance` / `-maximum-test-execution-time-allowance` (seconds), or per test `executionTimeAllowance` (XCTest) / `.timeLimit` (Swift Testing). XCTest rounds `executionTimeAllowance` up to whole minutes; the default is 10 minutes.
- DO inject time (a `Clock` or "now" closure), randomness, locale, time zone and calendar. Tests that read the real clock break at midnight, month ends and DST changes.
- DO isolate storage: in-memory `ModelConfiguration(isStoredInMemoryOnly: true)`, a `UserDefaults(suiteName:)` per test, temporary directories.
- DO reproduce flakiness before fixing it: `xcodebuild test … -only-testing:MyAppTests/SearchTests -test-iterations 50 -run-tests-until-failure`. Use `-retry-tests-on-failure` only to *measure* flakiness, never to hide it in CI.
- DON'T depend on test order. Swift Testing runs tests in parallel and in no fixed order by default.
- Disable or shorten animations only through an app-side launch flag you control (for example `UIView.setAnimationsEnabled(false)` under `-UITests`), and keep one smoke test with animations on.

## 10. Migrating from XCTest: where to stop

The mechanical conversion (assertions, `setUp`/`tearDown`, expectations, skips, known issues) is in Apple's `modernize-tests` skill; without it, follow section 3 and the Swift Testing docs. Decisions that stay ours:
- Keep in XCTest: UI tests (`XCUIApplication`), `performAccessibilityAudit`, `XCUIDevice` and the VoiceOver service, `measure(metrics:)` performance tests, Objective-C tests.
- Migrate file by file; both frameworks can share a target. Don't mix assertion styles inside one test, even though Swift 6.4 lets each report inside the other.
- XCTest classes often shared static state because tests ran serially. After moving, make that state per-instance or mark the suite `.serialized` (section 9).

## 11. StoreKit Testing in tests

Create a StoreKit configuration file (`.storekit`) with your products, add it to the test target (or reference it), then drive purchases from code with `SKTestSession` (`import StoreKitTest`).
```swift
import StoreKit
import StoreKitTest
import Testing

@Suite(.serialized)            // one session changes global StoreKit state
struct PurchaseTests {
    @Test func purchaseUnlocksPro() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()

        let transaction = try await session.buyProduct(identifier: "pro.monthly")
        let store = Entitlements()
        await store.refresh()
        #expect(store.isPro)
        #expect(transaction.productID == "pro.monthly")
    }

    @Test func purchaseFailureShowsNoUnlock() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.clearTransactions()
        try await session.setSimulatedError(.purchase(.productUnavailable), forAPI: .purchase)
        let store = Entitlements()
        await store.purchase(id: "pro.monthly")
        #expect(!store.isPro)
        #expect(store.lastError != nil)
    }
}
```
- Cover: success; user cancel (no error UI); pending (`session.askToBuyEnabled = true`, then `approveAskToBuyTransaction(identifier:)` or `declineAskToBuyTransaction(identifier:)`); refund (`refundTransaction(identifier:)`, then entitlement removed); expiry (`expireSubscription(productIdentifier:)`); renewal (`forceRenewalOfSubscription(productIdentifier:)` or `timeRate`); billing retry and grace period (`shouldEnterBillingRetryOnRenewal`, `billingGracePeriodIsEnabled`); interrupted purchases (`interruptedPurchasesEnabled`); a different `storefront` and `locale` for price formatting.
- `setSimulatedError(_:forAPI:)` (iOS 17+) replaces the deprecated `failTransactionsEnabled` / `failureError`. Failable APIs include `.loadProducts`, `.purchase`, `.verification`, `.appStoreSync`, `.subscriptionStatus`, `.appTransaction`, `.refundRequest`, `.offerCodeRedeem`.
- Testing in the app (not tests): select the configuration file in the scheme's Run options and use Xcode's transaction manager; that is the manual pass, this section is the automated one.
- StoreKit Testing proves your handling of transactions. It does not prove products are approved, priced or available in App Store Connect; check that in sandbox or TestFlight (see `release-readiness.md`).

## 12. Running tests from the command line

```sh
xcodebuild -list                                                     # schemes and test plans
xcodebuild test -scheme MyApp -destination 'platform=iOS Simulator,name=iPhone 17' \
  -testPlan MyAppTests -resultBundlePath build/Tests.xcresult \
  -test-timeouts-enabled YES -default-test-execution-time-allowance 60
xcodebuild test … -only-testing:MyAppTests/PriceFormatterTests       # one suite
xcodebuild test … -skip-testing:MyAppUITests                          # unit tests only
xcodebuild test … -enumerate-tests                                    # list what would run
xcrun xcresulttool get test-results summary --path build/Tests.xcresult   # pass/fail counts
```
- Report counts and the result bundle path (`verification.md` section 8). "Tests pass" without numbers is not a result.
- For Swift packages: `swift test`, `swift test --filter PriceFormatterTests`; Swift 6.4 adds `--repeat-until` for flaky hunts (see `whats-new-ios27.md`).
