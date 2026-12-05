import Foundation
import XCTest
@testable import LabCore

final class ScenariosTests: XCTestCase {
    func testLateSearchCannotOverwriteNewest() {
        for variant in Variant.allCases {
            var state = SearchTrial()
            let slow = state.start()
            let fast = state.start()
            state.finish(fast, result: "Orion", variant: variant)
            XCTAssertEqual(state.results, "Orion")
            state.finish(slow, result: "Oak", variant: variant)
            XCTAssertEqual(state.results, variant == .broken ? "Oak" : "Orion")
        }
    }

    func testUndoUsesIdentityAndNeighbors() {
        for variant in Variant.allCases {
            var state = TrailQueue()
            state.deleteSecondOak()
            state.prepend()
            state.undo(variant)
            state.undo(variant)
            XCTAssertEqual(state.rows.map(\.id), variant == .broken ? [5, 1, 3, 2, 4] : [5, 1, 2, 3, 4])
            XCTAssertEqual(state.rows.filter { $0.name == "Oak" }.count, 2)
        }
    }

    func testRedoReappliesDeletionAndNewEditClearsRedo() {
        var state = TrailQueue()
        state.deleteSecondOak()
        state.undo(.repaired)
        XCTAssertTrue(state.canRedo)
        state.redo(.repaired)
        XCTAssertEqual(state.rows.map(\.id), [1, 2, 4])
        XCTAssertFalse(state.canRedo)
        XCTAssertTrue(state.canUndo)

        state.undo(.repaired)
        XCTAssertTrue(state.canRedo)
        state.prepend()
        XCTAssertFalse(state.canRedo)
    }

    func testRecurrenceKeepsWallClockAcrossDST() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let formatter = ISO8601DateFormatter()
        let start = try XCTUnwrap(formatter.date(from: "2026-03-02T14:00:00Z"))
        let good = try XCTUnwrap(LocalDate.nextWeek(from: start, in: zone, variant: .repaired))
        let bad = try XCTUnwrap(LocalDate.nextWeek(from: start, in: zone, variant: .broken))
        XCTAssertEqual(formatter.string(from: good), "2026-03-09T13:00:00Z")
        XCTAssertEqual(formatter.string(from: bad), "2026-03-09T14:00:00Z")
    }

    func testMigrationPreservesDuplicateTextAndIDs() throws {
        let legacy = Data(#"{"notes":[{"id":"a","note":"Oak"},{"id":"b","note":"Oak"}]}"#.utf8)
        let repaired = try Archive.migrate(legacy, variant: .repaired)
        let entries = try JSONDecoder().decode([Archive.Entry].self, from: repaired)
        XCTAssertEqual(entries, [.init(id: "a", text: "Oak"), .init(id: "b", text: "Oak")])
        let broken = try Archive.migrate(legacy, variant: .broken)
        XCTAssertEqual(try JSONDecoder().decode([Archive.Entry].self, from: broken), [.init(id: "b", text: "Oak")])
    }

    func testMigrationDoesNotAcceptUnreadableInput() {
        XCTAssertThrowsError(try Archive.migrate(Data("corrupt".utf8), variant: .repaired))
    }

    func testStoreChecksSizesIndependently() {
        let expected = [StoreAsset("tr", "large", "r2"), StoreAsset("tr", "medium", "r2")]
        let mixed = [StoreAsset("tr", "large", "r1"), StoreAsset("tr", "medium", "r2")]
        XCTAssertEqual(ListingCheck.issues(expected: expected, observed: mixed), ["tr · large: stale (r1, expected r2)"])
        XCTAssertTrue(ListingCheck.issues(expected: expected, observed: expected).isEmpty)
        XCTAssertTrue(ListingCheck.issues(expected: [expected[1], expected[0]], observed: mixed, variant: .broken).isEmpty)
    }

    func testStoreRejectsMissingOrAmbiguousEvidence() {
        let item = StoreAsset("fr", "large", "r3")
        XCTAssertEqual(ListingCheck.issues(expected: [item], observed: []), ["fr · large: missing"])
        XCTAssertEqual(ListingCheck.issues(expected: [item], observed: [item, item]), ["fr · large: ambiguous"])
    }

    func testFormValidationRetriggersFocusOnRepeatedInvalidSubmitsAndClearsAfterFix() {
        var broken = FormValidation()
        broken.submit(title: "   ", variant: .broken)
        broken.submit(title: "", variant: .broken)
        XCTAssertTrue(broken.isInvalid)
        XCTAssertEqual(broken.focusTarget, .none)
        XCTAssertEqual(broken.focusAttempt, 0)

        var repaired = FormValidation()
        repaired.submit(title: "   ", variant: .repaired)
        XCTAssertEqual(repaired.focusTarget, .error)
        XCTAssertEqual(repaired.focusAttempt, 1)
        repaired.submit(title: "", variant: .repaired)
        XCTAssertEqual(repaired.focusAttempt, 2)
        repaired.submit(title: "Quarterly checklist", variant: .repaired)
        XCTAssertFalse(repaired.isInvalid)
        XCTAssertNil(repaired.errorMessage)
        XCTAssertEqual(repaired.focusTarget, .none)
        XCTAssertEqual(repaired.savedTitle, "Quarterly checklist")
    }

    func testRouteParserIgnoresQueryOrderAndRejectsInvalidURLs() throws {
        let allowed: Set<String> = ["archive", "search"]
        let urlA = try XCTUnwrap(URL(string: "lumolab://recipe/archive?source=widget&variant=repaired"))
        let urlB = try XCTUnwrap(URL(string: "lumolab://recipe/archive?variant=repaired&source=widget"))
        XCTAssertEqual(RouteResolver.parse(urlA, allowedIDs: allowed), RouteRequest(recipeID: "archive", preferredVariant: .repaired))
        XCTAssertEqual(RouteResolver.parse(urlB, allowedIDs: allowed), RouteRequest(recipeID: "archive", preferredVariant: .repaired))

        let badScheme = try XCTUnwrap(URL(string: "https://recipe/archive"))
        let unknownRecipe = try XCTUnwrap(URL(string: "lumolab://recipe/nonexistent"))
        let extraPath = try XCTUnwrap(URL(string: "lumolab://recipe/archive/extra"))
        XCTAssertNil(RouteResolver.parse(badScheme, allowedIDs: allowed))
        XCTAssertNil(RouteResolver.parse(unknownRecipe, allowedIDs: allowed))
        XCTAssertNil(RouteResolver.parse(extraPath, allowedIDs: allowed))
    }

    func testRouteApplicationDeduplicatesInRepairAndStacksInBroken() {
        let req = RouteRequest(recipeID: "archive")
        XCTAssertEqual(RouteResolver.apply(req, to: [], variant: .repaired), ["archive"])
        XCTAssertEqual(RouteResolver.apply(req, to: ["archive"], variant: .repaired), ["archive"])
        XCTAssertEqual(RouteResolver.apply(req, to: ["search"], variant: .repaired), ["archive"])
        XCTAssertEqual(RouteResolver.apply(req, to: ["archive"], variant: .broken), ["archive", "archive"])
    }

    func testVoiceControlNamesStartWithTheVisibleTitleOnlyInRepair() {
        let titles = ["Mute sample", "Unmute sample"]
        let label = "Mute sample sounds"
        XCTAssertNil(VoiceControlNames.inputLabels(visibleTitle: "Mute sample", otherTitles: titles,
                                                   accessibilityLabel: label, variant: .broken))
        XCTAssertEqual(VoiceControlNames.inputLabels(visibleTitle: "Unmute sample", otherTitles: titles,
                                                     accessibilityLabel: label, variant: .repaired),
                       ["Unmute sample", "Mute sample", "Mute sample sounds"])
        XCTAssertEqual(VoiceControlNames.inputLabels(visibleTitle: "Mute sample", otherTitles: titles,
                                                     accessibilityLabel: label, variant: .repaired)?.first,
                       "Mute sample")
    }
}
