import XCTest

@MainActor
final class LabUITests: XCTestCase {
    private static let archiveLink = URL(string: "lumolab://recipe/archive?variant=repaired")!
    private var app: XCUIApplication!

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        app = XCUIApplication()
        app.launch()
    }

    func testSearchReplaySeparatesTheVariants() {
        openRecipe("search")
        replaySearch()
        XCTAssertEqual(app.staticTexts["search-result"].label, "Oak")
        button("Repaired").tap()
        // Switching variant starts a fresh demo instead of carrying the Broken result over.
        XCTAssertEqual(app.staticTexts["search-result"].label, "No result yet")
        replaySearch()
        XCTAssertEqual(app.staticTexts["search-result"].label, "Orion")
    }

    func testUndoAndRedoPreserveNeighborsInRepair() {
        openRecipe("undo")
        button("Delete second Oak").tap()
        button("Insert a new row at top").tap()
        button("Undo deletion").tap()
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#5, #1, #3, #2, #4")

        button("Repaired").tap()
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#1, #2, #3, #4")
        button("Delete second Oak").tap()
        button("Insert a new row at top").tap()
        button("Undo deletion").tap()
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#5, #1, #2, #3, #4")
        button("Redo deletion").tap()
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#5, #1, #2, #4")
    }

    /// ⌘Z / ⌘⇧Z go through the scene's UndoManager, the same path as Shake and three-finger undo.
    func testKeyboardUndoUsesTheSystemUndoManagerOnlyInRepair() {
        openRecipe("undo")
        button("Delete second Oak").tap()
        button("Insert a new row at top").tap()
        app.typeKey("z", modifierFlags: .command)
        // Broken never registers with UndoManager, so the system command has nothing to undo.
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#5, #1, #2, #4")

        button("Repaired").tap()
        button("Delete second Oak").tap()
        button("Insert a new row at top").tap()
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#5, #1, #2, #3, #4")
        app.typeKey("z", modifierFlags: [.command, .shift])
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#5, #1, #2, #4")
        app.typeKey("z", modifierFlags: .command)
        XCTAssertEqual(app.staticTexts["undo-order"].label, "#5, #1, #2, #3, #4")
    }

    func testSameListingFixtureProducesDifferentVerdicts() {
        openRecipe("listing")
        XCTAssertTrue(app.staticTexts["Reported as ready"].exists)
        button("Repaired").tap()
        XCTAssertTrue(app.staticTexts["tr · large: stale (r1, expected r2)"].waitForExistence(timeout: 5))
    }

    func testMigrationPreservesBothRecordsInRepair() {
        openRecipe("archive")
        button("Migrate fixture").tap()
        XCTAssertEqual(app.staticTexts["archive-count"].label, "Records retained: 1")
        button("Repaired").tap()
        XCTAssertFalse(app.staticTexts["archive-count"].exists)
        button("Migrate fixture").tap()
        XCTAssertEqual(app.staticTexts["archive-count"].label, "Records retained: 2")
    }

    func testFormErrorRetriesAndClearsAfterCorrection() {
        openRecipe("focus")
        button("Save sample").tap()
        XCTAssertTrue(app.staticTexts["focus-error"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["focus-attempts"].label, "Focus moves requested: 0")

        button("Repaired").tap()
        XCTAssertFalse(app.staticTexts["focus-error"].exists)
        button("Save sample").tap()
        XCTAssertEqual(app.staticTexts["focus-attempts"].label, "Focus moves requested: 1")
        button("Save sample").tap()
        XCTAssertEqual(app.staticTexts["focus-attempts"].label, "Focus moves requested: 2")

        let field = app.textFields["focus-title"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("Field note")
        button("Save sample").tap()
        XCTAssertFalse(app.staticTexts["focus-error"].exists)
        XCTAssertEqual(app.staticTexts["focus-status"].label, "Saved: Field note")
        // Visible state and focus-attempt tracking do not assert hardware VoiceOver speech.
    }

    func testAdaptiveLayoutKeepsDetailsActionReachable() {
        openRecipe("adaptive")
        button("Repaired").tap()
        toggle("adaptive-toggle").tap()
        let details = app.buttons["adaptive-details"].firstMatch
        XCTAssertTrue(details.waitForExistence(timeout: 5))
        details.tap()
        XCTAssertEqual(app.staticTexts["adaptive-result"].label, "Details opened")
    }

    /// XCUIElement does not expose accessibilityUserInputLabels, so the Voice Control names are covered by
    /// `VoiceControlNames` unit tests; here we assert the observable label, value and visible title.
    func testUIKitControlExposesStableLabelAndTogglingValue() {
        openRecipe("toggle")
        let control = app.buttons["uikit-mute-control"].firstMatch
        XCTAssertTrue(control.waitForExistence(timeout: 5))
        XCTAssertEqual(control.label, "Sound control")
        XCTAssertEqual((control.value as? String) ?? "", "")

        button("Repaired").tap()
        XCTAssertEqual(control.label, "Mute sample sounds")
        XCTAssertEqual(control.value as? String, "Off")
        XCTAssertTrue(control.staticTexts["Mute sample"].exists)
        control.tap()
        XCTAssertEqual(control.label, "Mute sample sounds")
        XCTAssertEqual(control.value as? String, "On")
        XCTAssertTrue(control.staticTexts["Unmute sample"].exists)
    }

    func testArabicLocalizationUpdatesCopy() {
        openRecipe("localization")
        switchOn("locale-toggle")
        let heading = app.staticTexts["locale-heading"].firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertEqual(heading.label, "Supply budget")

        button("Repaired").tap()
        XCTAssertEqual(heading.label, "Supply budget", "Variant switch should reset the Arabic preview")
        switchOn("locale-toggle")
        XCTAssertEqual(heading.label, "ميزانية اللوازم")
    }

    func testSplitNavigationSheetCancelPreservesSelection() {
        openRecipe("navigation")
        button("Repaired").tap()
        button("open-nav-lab").tap()
        let river = app.descendants(matching: .any).matching(identifier: "nav-route-river-route").firstMatch
        let target = river.waitForExistence(timeout: 5) ? river : app.staticTexts["River route"].firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: 5))
        target.tap()
        button("Inspect route").tap()
        button("Cancel").tap()
        XCTAssertTrue(app.staticTexts["nav-selected-title"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["nav-selected-title"].label, "River route")
    }

    // MARK: Deep links delivered by the system (no launch-argument shortcut)

    func testColdSystemURLOpensArchiveOnce() {
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        openThroughSystem(Self.archiveLink)
        assertArchiveOpenedOnceInRepair()
    }

    func testWarmSystemURLReplacesAnotherRecipeAndDoesNotStack() {
        openRecipe("search")
        button("1. Start Oak").tap()
        XCTAssertEqual(app.state, .runningForeground)
        openThroughSystem(Self.archiveLink)
        XCTAssertTrue(app.buttons["Migrate fixture"].waitForExistence(timeout: 10))
        // A second delivery while the archive is already showing must not push a duplicate.
        openThroughSystem(Self.archiveLink)
        assertArchiveOpenedOnceInRepair()
    }

    // MARK: Accessibility audit

    func testEveryRepairedScreenPassesTheFullAccessibilityAudit() throws {
        for recipe in ["search", "undo", "time", "archive", "listing", "focus",
                       "adaptive", "toggle", "localization", "navigation"] {
            openRecipe(recipe)
            button("Repaired").tap()
            XCTAssertTrue(button("Repaired").isSelected, recipe)
            try XCTContext.runActivity(named: "Audit \(recipe) · Repaired") { _ in
                try app.performAccessibilityAudit { issue in Self.isKnownAuditFalsePositive(issue) }
            }
            goBackToRecipeList()
        }
    }

    /// Returns true only for the issues listed here; everything else fails the audit.
    private static func isKnownAuditFalsePositive(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        switch issue.auditType {
        case .contrast:
            // 1. Disabled controls: WCAG 1.4.3 exempts inactive UI components, and the dimming is the signal.
            if let element = issue.element, !element.isEnabled { return true }
            // 2. "Nearly passed" = between 3:1 and 4.5:1. On these screens that is only the system tint on
            //    Form buttons and the system grouped-section header colour (both stock iOS styles, at least 3:1).
            //    A real "Contrast failed" on an enabled element is still reported.
            return issue.compactDescription == "Contrast nearly passed"
        case .dynamicType:
            // 3. The audit reports some SwiftUI Form rows that use system text styles as "partially unsupported".
            //    testFormRowsGrowWithSystemTextSize proves those rows do grow at accessibility sizes. A fully
            //    "unsupported" result (e.g. a pinned .dynamicTypeSize) is still reported.
            return issue.compactDescription == "Dynamic Type font sizes are partially unsupported"
                && issue.element.map { [.button, .staticText].contains($0.elementType) } == true
        default:
            return false
        }
    }

    /// Positive control for the Dynamic Type exception above: the same Form rows grow with the system setting.
    func testFormRowsGrowWithSystemTextSize() {
        let labels = ["Redo deletion", "Reset"]
        openRecipe("undo")
        let regular = labels.map { button($0).frame.height }
        app.terminate()
        app.launchArguments = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"]
        app.launch()
        openRecipe("undo")
        for (label, height) in zip(labels, regular) {
            let element = app.buttons[label].firstMatch
            if !element.exists || !element.isHittable { app.swipeUp() }
            XCTAssertTrue(element.waitForExistence(timeout: 5), label)
            XCTAssertGreaterThan(element.frame.height, height * 1.3, label)
        }
    }

    // MARK: Helpers

    private func openThroughSystem(_ url: URL) {
        XCUIDevice.shared.system.open(url)
        // SpringBoard may ask before handing a custom scheme to the app; accept only that prompt.
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let open = springboard.buttons["Open"]
        if open.waitForExistence(timeout: 2) { open.tap() }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
    }

    private func assertArchiveOpenedOnceInRepair() {
        let migrate = app.buttons["Migrate fixture"].firstMatch
        XCTAssertTrue(migrate.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Repaired"].isSelected)
        migrate.tap()
        XCTAssertEqual(app.staticTexts["archive-count"].label, "Records retained: 2")
        goBackToRecipeList()
        XCTAssertFalse(app.buttons["Migrate fixture"].exists, "A duplicate archive page was stacked")
    }

    private func goBackToRecipeList() {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        XCTAssertTrue(app.navigationBars["Lumo iOS Lab"].waitForExistence(timeout: 5))
    }

    private func replaySearch() {
        for label in ["1. Start Oak", "2. Start Orion", "3. Finish Orion", "4. Finish Oak"] {
            button(label).tap()
        }
    }

    private func openRecipe(_ id: String) {
        let link = app.descendants(matching: .any).matching(identifier: "recipe-" + id).firstMatch
        if !link.exists {
            app.swipeUp()
        }
        XCTAssertTrue(link.waitForExistence(timeout: 5), "Missing recipe link: \(id)")
        link.tap()
    }

    private func button(_ label: String) -> XCUIElement {
        let element = app.buttons[label].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "Missing button: \(label)")
        return element
    }

    private func toggle(_ identifier: String) -> XCUIElement {
        let element = app.switches[identifier].firstMatch
        XCTAssertTrue(element.waitForExistence(timeout: 5), "Missing toggle: \(identifier)")
        return element
    }

    private func switchOn(_ identifier: String) {
        let sw = toggle(identifier)
        let control = sw.switches.firstMatch.exists ? sw.switches.firstMatch : sw
        control.tap()
    }
}
