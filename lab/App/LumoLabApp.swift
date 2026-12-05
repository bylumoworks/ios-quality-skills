import Foundation
import SwiftUI
import UIKit

enum Recipe: String, CaseIterable, Identifiable {
    case search, undo, time, archive, listing, focus, adaptive, toggle, localization, navigation
    var id: String { rawValue }
    static let allIDs = Set(allCases.map(\.rawValue))
    var title: LocalizedStringResource {
        switch self {
        case .search: "Late search result"
        case .undo: "Undo after a list changes"
        case .time: "A weekly event crosses DST"
        case .archive: "Keep notes during an upgrade"
        case .listing: "One storefront slot is stale"
        case .focus: "Find the error with VoiceOver"
        case .adaptive: "Keep actions reachable at large text"
        case .toggle: "Expose control state with UIKit"
        case .localization: "Match language, format and direction"
        case .navigation: "Keep selection after a sheet closes"
        }
    }
    /// Short enough for an inline navigation bar at large text sizes; the list shows the full title.
    var shortTitle: LocalizedStringResource {
        switch self {
        case .search: "Late search"
        case .undo: "Undo"
        case .time: "Recurrence"
        case .archive: "Migration"
        case .listing: "Storefront"
        case .focus: "Error focus"
        case .adaptive: "Large text"
        case .toggle: "UIKit toggle"
        case .localization: "Localization"
        case .navigation: "Selection"
        }
    }
    var icon: String {
        switch self {
        case .search: "magnifyingglass"
        case .undo: "arrow.uturn.backward"
        case .time: "calendar"
        case .archive: "archivebox"
        case .listing: "rectangle.on.rectangle"
        case .focus: "accessibility"
        case .adaptive: "textformat.size"
        case .toggle: "switch.2"
        case .localization: "character.bubble"
        case .navigation: "sidebar.left"
        }
    }
}

extension Variant {
    var title: LocalizedStringResource {
        switch self {
        case .broken: "Broken"
        case .repaired: "Repaired"
        }
    }
}

struct RouteDestination: Hashable {
    let recipe: Recipe
    let initialVariant: Variant
}

@main
struct LumoLabApp: App {
    @State private var path: [RouteDestination] = []

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $path) {
                List(Recipe.allCases) { recipe in
                    NavigationLink(value: RouteDestination(recipe: recipe, initialVariant: .broken)) {
                        Label { Text(recipe.title) } icon: { Image(systemName: recipe.icon) }
                    }
                    .accessibilityIdentifier("recipe-" + recipe.id)
                }
                .navigationTitle("Lumo iOS Lab")
                .navigationDestination(for: RouteDestination.self) { dest in
                    // Identity per destination: when a link swaps the stack's only entry, the new page must not
                    // inherit the previous page's @State (e.g. its selected variant).
                    RecipePage(recipe: dest.recipe, initialVariant: dest.initialVariant)
                        .id(dest)
                }
            }
            // Cold and warm launches both arrive here; the resolver replaces the stack instead of appending.
            .onOpenURL { handle(url: $0) }
        }
    }

    private func handle(url: URL) {
        guard let request = RouteResolver.parse(url, allowedIDs: Recipe.allIDs) else { return }
        let updated = RouteResolver.apply(request, to: path.map(\.recipe.rawValue), variant: .repaired)
        let preferred = request.preferredVariant ?? .broken
        path = updated.compactMap { id in
            Recipe(rawValue: id).map { RouteDestination(recipe: $0, initialVariant: preferred) }
        }
    }
}

struct RecipePage: View {
    let recipe: Recipe
    @State private var variant: Variant

    init(recipe: Recipe, initialVariant: Variant = .broken) {
        self.recipe = recipe
        self._variant = State(initialValue: initialVariant)
    }

    var body: some View {
        Form {
            Section("Implementation") {
                Picker("Implementation", selection: $variant) {
                    ForEach(Variant.allCases) { value in Text(value.title).tag(value) }
                }
                .pickerStyle(.segmented)
            }
            // A new identity per variant gives the demo fresh state, so a Broken run never leaks into Repaired.
            demo.id(variant)
        }
        .navigationTitle(Text(recipe.shortTitle))
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var demo: some View {
        switch recipe {
        case .search: SearchDemo(variant: variant)
        case .undo: UndoDemo(variant: variant)
        case .time: RecurrenceDemo(variant: variant)
        case .archive: ArchiveDemo(variant: variant)
        case .listing: ListingDemo(variant: variant)
        case .focus: FocusDemo(variant: variant)
        case .adaptive: AdaptiveDemo(variant: variant)
        case .toggle: UIKitToggleDemo(variant: variant)
        case .localization: LocalizationDemo(variant: variant)
        case .navigation: NavigationDemo(variant: variant)
        }
    }
}

struct SearchDemo: View {
    let variant: Variant
    @State private var state = SearchTrial()
    @State private var slow: Int?
    @State private var fast: Int?
    var body: some View {
        Section("Control response order") {
            Text("Start Oak, start Orion, then deliver Orion before Oak. The newest search should stay visible.")
            Button("1. Start Oak") { slow = state.start() }.disabled(slow != nil)
            Button("2. Start Orion") { fast = state.start() }.disabled(slow == nil || fast != nil)
            Button("3. Finish Orion") {
                if let fast { state.finish(fast, result: "Orion", variant: variant) }
                fast = nil
            }.disabled(fast == nil)
            Button("4. Finish Oak") {
                if let slow { state.finish(slow, result: "Oak", variant: variant) }
                slow = nil
            }.disabled(slow == nil || fast != nil || state.results.isEmpty)
            Group {
                if state.results.isEmpty { Text("No result yet") } else { Text(verbatim: state.results) }
            }
            .accessibilityIdentifier("search-result")
            Button("Reset") { state = SearchTrial(); slow = nil; fast = nil }
        }
    }
}

/// Reference type so the system UndoManager has a target; the neighbor logic stays in `TrailQueue`.
@MainActor @Observable
final class UndoDemoModel {
    var queue = TrailQueue()

    func deleteSecondOak(variant: Variant, undoManager: UndoManager?) {
        let before = queue.rows.count
        queue.deleteSecondOak()
        // Register only when a row was actually removed, so a repeated tap can't add an empty undo step.
        guard variant == .repaired, queue.rows.count < before, let undoManager else { return }
        registerUndoDeletion(in: undoManager)
    }

    func insertRow(variant: Variant, undoManager: UndoManager?) {
        let hadRedo = queue.canRedo
        queue.prepend()
        // A new edit clears Redo in TrailQueue; drop the system Redo too so ⌘⇧Z can't replay a stale deletion.
        if variant == .repaired, hadRedo { undoManager?.removeAllActions(withTarget: self) }
    }

    func reset(undoManager: UndoManager?) {
        undoManager?.removeAllActions(withTarget: self)
        queue = TrailQueue()
    }

    /// Shake, ⌘Z / ⌘⇧Z and the three-finger gestures all go through this registration.
    private func registerUndoDeletion(in manager: UndoManager) {
        let actionName = String(localized: "Delete Oak")
        manager.registerUndo(withTarget: self) { [weak manager] model in
            model.queue.undo(.repaired)
            guard let manager else { return }
            // Registered while undoing, so UndoManager files it on the Redo stack.
            manager.registerUndo(withTarget: model) { [weak manager] model in
                model.queue.redo(.repaired)
                if let manager { model.registerUndoDeletion(in: manager) }
            }
            manager.setActionName(actionName)
        }
        manager.setActionName(actionName)
    }
}

struct UndoDemo: View {
    let variant: Variant
    @Environment(\.undoManager) private var undoManager
    @State private var model = UndoDemoModel()

    var body: some View {
        Group {
            Section("Change the list before undo") {
                Button("Delete second Oak") { model.deleteSecondOak(variant: variant, undoManager: undoManager) }
                Button("Insert a new row at top") { model.insertRow(variant: variant, undoManager: undoManager) }
                Button("Undo deletion") {
                    if variant == .repaired, let undoManager { undoManager.undo() } else { model.queue.undo(variant) }
                }.disabled(!model.queue.canUndo)
                Button("Redo deletion") {
                    if variant == .repaired, let undoManager { undoManager.redo() } else { model.queue.redo(variant) }
                }.disabled(!model.queue.canRedo)
                Button("Reset") { model.reset(undoManager: undoManager) }
            }
            Section("Rows in order") {
                Text(verbatim: model.queue.rows.map { "#\($0.id)" }.joined(separator: ", "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("undo-order")
                ForEach(model.queue.rows) { row in Text(verbatim: "\(row.name) · #\(row.id)") }
            }
        }
        .onDisappear { undoManager?.removeAllActions(withTarget: model) }
    }
}

struct RecurrenceDemo: View {
    let variant: Variant
    var body: some View {
        Section("Fixed test date · New York") {
            Text("A meeting is scheduled for 09:00 on March 2, 2026. The next occurrence should also start at 09:00, even after the clock changes.")
            if let zone = TimeZone(identifier: "America/New_York"),
               let start = ISO8601DateFormatter().date(from: "2026-03-02T14:00:00Z"),
               let next = LocalDate.nextWeek(from: start, in: zone, variant: variant) {
                Text(next.formatted(.iso8601.year().month().day().timeZone(separator: .colon).time(includingFractionalSeconds: false)))
                Text(next.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "en_GB"), timeZone: zone)))
                    .accessibilityIdentifier("local-time")
            }
        }
    }
}

struct ArchiveDemo: View {
    let variant: Variant
    @State private var entries: [Archive.Entry]?
    @State private var failure = false
    var body: some View {
        Section("Migrate an in-memory v1 archive") {
            Text("Two records share a label but have different IDs. Both must survive the migration.")
            Button("Migrate fixture") {
                do {
                    let fixture = Data(#"{"notes":[{"id":"a","note":"Oak"},{"id":"b","note":"Oak"}]}"#.utf8)
                    let data = try Archive.migrate(fixture, variant: variant)
                    entries = try JSONDecoder().decode([Archive.Entry].self, from: data)
                    failure = false
                } catch { entries = nil; failure = true }
            }
            if let entries {
                Text("Records retained: \(entries.count)").accessibilityIdentifier("archive-count")
                ForEach(entries, id: \.id) { entry in Text(verbatim: "\(entry.id) · \(entry.text)") }
            }
            if failure { Text("Archive could not be read.") }
        }
    }
}

struct ListingDemo: View {
    let variant: Variant
    var body: some View {
        let medium = StoreAsset("tr", "medium", "r2")
        let large = StoreAsset("tr", "large", "r2")
        let observed = StoreAsset("tr", "large", "r1")
        let issues = ListingCheck.issues(expected: [medium, large], observed: [medium, observed], variant: variant)
        Section("Synthetic data · not a live App Store check") {
            Text("Expected: r2 in both Turkish screenshot slots")
            Text("Medium: r2 · Large: \(observed.revision)")
            if issues.isEmpty {
                Label("Reported as ready", systemImage: "checkmark.circle")
            } else {
                // Checker output is diagnostic data from LabCore, shown verbatim.
                ForEach(issues, id: \.self) { issue in
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: "exclamationmark.triangle").accessibilityHidden(true)
                        Text(verbatim: issue)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

struct FocusDemo: View {
    let variant: Variant
    @State private var title = ""
    @State private var validation = FormValidation()
    @AccessibilityFocusState(for: .voiceOver) private var errorFocused: Bool

    var body: some View {
        Section("Use VoiceOver on hardware") {
            TextField("Title", text: $title)
                .accessibilityIdentifier("focus-title")
            if validation.errorMessage != nil {
                Text("Enter a title before saving.")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("focus-error")
                    .accessibilityFocused($errorFocused)
            }
            if let saved = validation.savedTitle {
                Text("Saved: \(saved)")
                    .accessibilityIdentifier("focus-status")
            } else {
                Text("Focus moves requested: \(validation.focusAttempt)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("focus-attempts")
            }
            Button("Save sample") {
                validation.submit(title: title, variant: variant)
                if validation.focusTarget == .error {
                    // Yield one turn so a newly mounted error view receives VoiceOver focus,
                    // and clear/re-assign so repeated invalid taps re-trigger focus.
                    errorFocused = false
                    Task { @MainActor in
                        await Task.yield()
                        errorFocused = true
                    }
                } else {
                    errorFocused = false
                }
            }
            Button("Reset") {
                validation.reset()
                errorFocused = false
                title = ""
            }
        }
    }
}

struct AdaptiveDemo: View {
    let variant: Variant
    @State private var large = false
    @State private var didOpen = false

    var body: some View {
        Section("Small layout and accessibility type") {
            Toggle("Preview accessibility text", isOn: $large)
                .accessibilityIdentifier("adaptive-toggle")
            Group {
                if variant == .broken {
                    HStack {
                        title.lineLimit(1)
                        action
                    }.frame(height: 38).clipped()
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack {
                            title.fixedSize(horizontal: true, vertical: false)
                            action.fixedSize(horizontal: true, vertical: false)
                        }
                        VStack(alignment: .leading, spacing: 12) { title; action }
                    }
                }
            }
            // Off means "follow the system setting", not "pin to Large".
            .dynamicTypeSize(large ? .accessibility3 ... .accessibility3 : .xSmall ... .accessibility5)
            Text(didOpen ? "Details opened" : "No details opened")
                .accessibilityIdentifier("adaptive-result")
        }
    }

    private var title: some View {
        Text("Meeting follow-up and accessibility notes")
            .font(.body)
    }

    private var action: some View {
        Button("Details") { didOpen = true }.buttonStyle(.borderedProminent)
            .accessibilityIdentifier("adaptive-details")
    }
}

struct UIKitToggleDemo: View {
    let variant: Variant
    @State private var muted = false

    var body: some View {
        Section("Visual state vs accessibility value") {
            Text("Turn on VoiceOver and activate the control twice. Can you tell whether the next tap will mute or unmute?")
            Text(muted ? "Sample sounds are muted" : "Sample sounds are on")
            UIKitMuteControl(muted: $muted, variant: variant)
                .frame(minHeight: 44)
        }
    }
}

struct UIKitMuteControl: UIViewRepresentable {
    @Binding var muted: Bool
    let variant: Variant

    func makeUIView(context: Context) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFont.preferredFont(forTextStyle: .body)
            return attributes
        }
        let button = UIButton(configuration: configuration)
        button.contentHorizontalAlignment = .leading
        button.accessibilityIdentifier = "uikit-mute-control"
        button.addAction(UIAction { [weak coordinator = context.coordinator] _ in
            coordinator?.toggle()
        }, for: .touchUpInside)
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {
        context.coordinator.state = $muted
        let muteTitle = String(localized: "Mute sample")
        let unmuteTitle = String(localized: "Unmute sample")
        let visibleTitle = muted ? unmuteTitle : muteTitle
        button.configuration?.title = visibleTitle
        switch variant {
        case .broken:
            button.accessibilityLabel = String(localized: "Sound control")
            button.accessibilityValue = nil
        case .repaired:
            button.accessibilityLabel = String(localized: "Mute sample sounds")
            button.accessibilityValue = muted ? String(localized: "On") : String(localized: "Off")
        }
        // Voice Control: Repaired accepts what is on screen ("Mute sample"/"Unmute sample") as well as the label.
        // nil resets to UIKit's default, which derives the spoken name from the label only.
        button.accessibilityUserInputLabels = VoiceControlNames.inputLabels(
            visibleTitle: visibleTitle, otherTitles: [muteTitle, unmuteTitle],
            accessibilityLabel: button.accessibilityLabel ?? visibleTitle, variant: variant)
    }

    func makeCoordinator() -> Coordinator { Coordinator(state: $muted) }

    @MainActor final class Coordinator {
        var state: Binding<Bool>
        init(state: Binding<Bool>) { self.state = state }
        func toggle() { state.wrappedValue.toggle() }
    }
}

struct LocalizationDemo: View {
    let variant: Variant
    @State private var arabic = false

    var body: some View {
        let useArabic = arabic && variant == .repaired
        let language = useArabic ? "ar" : "en"
        let locale = Locale(identifier: useArabic ? "ar_SA" : "en_US")
        let heading = Self.localized("lab.locale.heading", language: language)
        let note = Self.localized("lab.locale.note", language: language)
        Section("Locale is independent of storefront") {
            Toggle("Preview Arabic", isOn: $arabic)
                .accessibilityIdentifier("locale-toggle")
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "shippingbox").accessibilityHidden(true)
                    Text(heading)
                        .accessibilityIdentifier("locale-heading")
                    Spacer()
                    Image(systemName: "arrow.forward")
                        .flipsForRightToLeftLayoutDirection(true)
                        .accessibilityHidden(true)
                }
                Text(Decimal(1250).formatted(.currency(code: "SAR").locale(locale)))
                    .fixedSize(horizontal: false, vertical: true)
                    // The riyal sign has no spoken name; give VoiceOver the full currency name instead.
                    .accessibilityLabel(Decimal(1250).formatted(.currency(code: "SAR").presentation(.fullName).locale(locale)))
                    .accessibilityIdentifier("locale-currency")
                Text(note)
                    .font(.footnote)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .environment(\.layoutDirection, useArabic ? .rightToLeft : .leftToRight)
        }
    }

    private static func localized(_ key: String, language: String) -> String {
        if let path = Bundle.main.path(forResource: language, ofType: "lproj"),
           let lprojBundle = Bundle(path: path) {
            return lprojBundle.localizedString(forKey: key, value: nil, table: "Localizable")
        }
        return String(localized: String.LocalizationValue(key), bundle: .main, locale: Locale(identifier: language))
    }
}

struct NavigationDemo: View {
    let variant: Variant
    @State private var presenting = false
    var body: some View {
        Section("Inspect a detail without losing your place") {
            Text("Select a record, open its editor and close without saving. Compare where you land.")
            Button("Open adaptive navigation lab") { presenting = true }
                .accessibilityIdentifier("open-nav-lab")
                .fullScreenCover(isPresented: $presenting) { SelectionLab(variant: variant) }
        }
    }
}

/// Stable raw values feed accessibility identifiers; titles are localized separately.
enum DemoRoute: String, CaseIterable, Identifiable, Hashable {
    case north = "north-route", river = "river-route"
    var id: String { rawValue }
    var title: LocalizedStringResource {
        switch self {
        case .north: "North route"
        case .river: "River route"
        }
    }
}

struct SelectionLab: View {
    let variant: Variant
    @Environment(\.dismiss) private var dismiss
    @State private var selection: DemoRoute?
    @State private var compactColumn: NavigationSplitViewColumn = .sidebar
    @State private var edit = false

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $compactColumn) {
            List(DemoRoute.allCases, selection: $selection) { route in
                NavigationLink(value: route) { Text(route.title) }
                    .accessibilityIdentifier("nav-route-" + route.rawValue)
            }
            .navigationTitle("Routes")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Exit") { dismiss() } } }
        } detail: {
            if let selection {
                VStack(spacing: 14) {
                    Text(selection.title)
                        .font(.title2)
                        .accessibilityIdentifier("nav-selected-title")
                    Button("Inspect route") { edit = true }.buttonStyle(.borderedProminent)
                }
                .sheet(isPresented: $edit, onDismiss: {
                    // Simulated defect: Broken treats cancelling the sheet as a navigation reset.
                    if variant == .broken { self.selection = nil }
                }) {
                    NavigationStack {
                        Text("Draft for \(String(localized: selection.title))").padding()
                            .navigationTitle("Route editor")
                            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { edit = false } } }
                    }
                    .presentationDetents([.medium, .large])
                }
            } else {
                ContentUnavailableView("Choose a route", systemImage: "map")
                    .accessibilityIdentifier("nav-empty-state")
            }
        }
    }
}

// MARK: - Previews

#Preview("Recipe page") { NavigationStack { RecipePage(recipe: .undo, initialVariant: .repaired) } }
#Preview("Search") { Form { SearchDemo(variant: .repaired) } }
#Preview("Undo") { Form { UndoDemo(variant: .repaired) } }
#Preview("Recurrence") { Form { RecurrenceDemo(variant: .repaired) } }
#Preview("Archive") { Form { ArchiveDemo(variant: .repaired) } }
#Preview("Listing") { Form { ListingDemo(variant: .repaired) } }
#Preview("Focus") { Form { FocusDemo(variant: .repaired) } }
#Preview("Adaptive") { Form { AdaptiveDemo(variant: .repaired) } }
#Preview("UIKit toggle") { Form { UIKitToggleDemo(variant: .repaired) } }
#Preview("Localization") { Form { LocalizationDemo(variant: .repaired) } }
#Preview("Navigation") { Form { NavigationDemo(variant: .repaired) } }
#Preview("Selection lab") { SelectionLab(variant: .repaired) }
