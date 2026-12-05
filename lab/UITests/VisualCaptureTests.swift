import XCTest

/// Visual evidence for `Checks/capture.sh`: Broken vs Repaired × light/dark × default/AX XXXL text.
///
/// Both settings come from outside the app, and every combination gets a fresh launch:
/// - Text size: the `-UIPreferredContentSizeCategoryName` launch argument, which UIKit reads as the system size, so
///   the adaptive recipe follows the real Dynamic Type setting, not its in-app preview toggle.
/// - Appearance: `xcrun simctl ui <UDID> appearance light|dark`, set by capture.sh before each run and passed here as
///   `LUMO_CAPTURE_APPEARANCE` only to name the files. (On iOS 27.2 the `-UIUserInterfaceStyle Dark` launch argument
///   is ignored: the captures stayed light.)
///
/// Skipped unless `LUMO_CAPTURE_APPEARANCE` reaches the runner (capture.sh passes `TEST_RUNNER_LUMO_CAPTURE_APPEARANCE`),
/// so `./Checks/verify.sh <UDID>` does not spend time on screenshots.
@MainActor
final class VisualCaptureTests: XCTestCase {
    private enum Appearance: String { case light, dark }
    private enum TextSize: String, CaseIterable {
        case `default`, ax5
        var category: String {
            switch self {
            case .default: "UICTContentSizeCategoryL"
            case .ax5: "UICTContentSizeCategoryAccessibilityXXXL"
            }
        }
    }
    private enum Variant: String, CaseIterable {
        case broken, repaired
        var pickerLabel: String { self == .broken ? "Broken" : "Repaired" }
    }

    private var app: XCUIApplication!
    private var appearance = Appearance.light

    override func setUp() async throws {
        try await super.setUp()
        guard let value = ProcessInfo.processInfo.environment["LUMO_CAPTURE_APPEARANCE"] else {
            throw XCTSkip("Visual capture runs only through Checks/capture.sh")
        }
        appearance = try XCTUnwrap(Appearance(rawValue: value), "LUMO_CAPTURE_APPEARANCE must be light or dark")
        continueAfterFailure = false
    }

    /// Broken: one clipped 38 pt line hides the wrapped title and the Details button at AX XXXL.
    func testAdaptive() {
        captureMatrix(recipe: "adaptive") { app, _ in
            // The in-app "Preview accessibility text" toggle stays off; only the system size drives layout.
            XCTAssertEqual(app.switches["adaptive-toggle"].firstMatch.value as? String, "0")
            // The row under the demo, so the whole (clipped or stacked) demo row is on screen.
            Self.scrollIntoView(app.staticTexts["adaptive-result"].firstMatch, in: app)
        }
    }

    /// Broken ignores the Arabic preview switch; Repaired shows the Arabic catalog entry, ar_SA currency and RTL.
    func testLocalization() {
        captureMatrix(recipe: "localization") { app, _ in
            let sw = app.switches["locale-toggle"].firstMatch
            XCTAssertTrue(sw.waitForExistence(timeout: 5))
            let control = sw.switches.firstMatch.exists ? sw.switches.firstMatch : sw
            control.tap()
            XCTAssertEqual(sw.value as? String, "1")
            Self.scrollIntoView(app.staticTexts["locale-currency"].firstMatch, in: app)
        }
    }

    /// Select River route, open the editor sheet, Cancel. Broken drops the selection; Repaired keeps River route.
    func testNavigation() {
        captureMatrix(recipe: "navigation") { app, variant in
            let open = app.buttons["open-nav-lab"].firstMatch
            Self.scrollIntoView(open, in: app)
            open.tap()
            let river = app.descendants(matching: .any).matching(identifier: "nav-route-river-route").firstMatch
            XCTAssertTrue(river.waitForExistence(timeout: 5))
            river.tap()
            let inspect = app.buttons["Inspect route"].firstMatch
            XCTAssertTrue(inspect.waitForExistence(timeout: 5))
            inspect.tap()
            let cancel = app.buttons["Cancel"].firstMatch
            XCTAssertTrue(cancel.waitForExistence(timeout: 5))
            cancel.tap()
            XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
            if variant == .repaired {
                XCTAssertTrue(app.staticTexts["nav-selected-title"].waitForExistence(timeout: 5))
            }
        }
    }

    // MARK: Matrix

    private func captureMatrix(recipe: String, prepare: (XCUIApplication, Variant) -> Void) {
        for size in TextSize.allCases {
            for variant in Variant.allCases {
                let name = "\(recipe)-\(variant.rawValue)-\(appearance.rawValue)-\(size.rawValue)"
                XCTContext.runActivity(named: name) { _ in
                    launch(size: size)
                    openRecipe(recipe)
                    let picker = app.buttons[variant.pickerLabel].firstMatch
                    XCTAssertTrue(picker.waitForExistence(timeout: 5))
                    if !picker.isSelected { picker.tap() }
                    XCTAssertTrue(picker.isSelected)
                    prepare(app, variant)
                    let attachment = XCTAttachment(screenshot: stableScreenshot())
                    attachment.name = name + ".png"
                    attachment.lifetime = .keepAlways
                    add(attachment)
                }
            }
        }
        app?.terminate()
    }

    private func launch(size: TextSize) {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", size.category]
        app.launch()
        XCTAssertTrue(app.navigationBars["Lumo iOS Lab"].waitForExistence(timeout: 10))
    }

    private func openRecipe(_ id: String) {
        let link = app.descendants(matching: .any).matching(identifier: "recipe-" + id).firstMatch
        Self.scrollIntoView(link, in: app)
        link.tap()
        XCTAssertTrue(app.buttons["Broken"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Small slow drags (not velocity-based swipes, so no inertia) until the element is hittable and its bottom edge
    /// clears the home indicator.
    private static func scrollIntoView(_ element: XCUIElement, in app: XCUIApplication) {
        func visible() -> Bool {
            element.exists && element.isHittable && element.frame.maxY <= app.frame.maxY - 60
        }
        for _ in 0..<12 where !visible() {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertTrue(element.waitForExistence(timeout: 5))
        XCTAssertTrue(element.isHittable)
    }

    /// Waits for transitions, toggle animations, scroll indicators and the home indicator's fade (which starts
    /// about 2 s after the last scroll and made a fixed 2 s wait nondeterministic), then returns a screenshot once
    /// the screen has not changed for 1.5 s.
    private func stableScreenshot() -> XCUIScreenshot {
        pause(2.0)
        var last = XCUIScreen.main.screenshot()
        var unchanged = 0
        for _ in 0..<26 where unchanged < 3 {
            pause(0.5)
            let next = XCUIScreen.main.screenshot()
            unchanged = next.pngRepresentation == last.pngRepresentation ? unchanged + 1 : 0
            last = next
        }
        XCTAssertEqual(unchanged, 3, "Screen never stopped changing")
        return last
    }

    private func pause(_ seconds: TimeInterval) {
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "pause")], timeout: seconds)
    }
}
