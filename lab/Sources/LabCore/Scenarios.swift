import Foundation

public enum Variant: String, CaseIterable, Identifiable {
    case broken = "Broken", repaired = "Repaired"
    public var id: Self { self }
}

public struct SearchTrial {
    public private(set) var results = ""
    private var current = 0
    public init() {}
    public mutating func start() -> Int { current += 1; return current }
    public mutating func finish(_ ticket: Int, result: String, variant: Variant) {
        if variant == .broken || current == ticket { results = result }
    }
}

public struct Trail: Identifiable, Equatable {
    public let id: Int
    public let name: String
    public init(_ id: Int, _ name: String) { self.id = id; self.name = name }
}

public struct TrailQueue {
    private struct Ticket {
        let item: Trail
        let index: Int
        let previous: Int?
        let next: Int?
    }
    public private(set) var rows = [Trail(1, "Oak"), Trail(2, "Lake"), Trail(3, "Oak"), Trail(4, "Hill")]
    private var ticket: Ticket? = nil
    private var redoItemID: Int? = nil
    public var canUndo: Bool { ticket != nil }
    public var canRedo: Bool { redoItemID != nil }
    public init() {}
    public mutating func deleteSecondOak() {
        guard let index = rows.firstIndex(where: { $0.id == 3 }) else { return }
        let previous = index > 0 ? rows[index - 1].id : nil
        let next = index + 1 < rows.count ? rows[index + 1].id : nil
        ticket = Ticket(item: rows.remove(at: index), index: index, previous: previous, next: next)
        redoItemID = nil
    }
    public mutating func prepend() {
        guard !rows.contains(where: { $0.id == 5 }) else { return }
        rows.insert(Trail(5, "New"), at: 0)
        redoItemID = nil
    }
    public mutating func undo(_ variant: Variant) {
        guard let ticket else { return }
        self.ticket = nil
        guard !rows.contains(where: { $0.id == ticket.item.id }) else { return }
        let next = rows.firstIndex { $0.id == ticket.next }
        let previous = rows.firstIndex { $0.id == ticket.previous }
        let original = min(ticket.index, rows.count)
        let position = variant == .broken ? original : (next ?? previous.map { $0 + 1 } ?? original)
        rows.insert(ticket.item, at: position)
        redoItemID = variant == .repaired ? ticket.item.id : nil
    }
    public mutating func redo(_ variant: Variant) {
        guard variant == .repaired, let id = redoItemID,
              let index = rows.firstIndex(where: { $0.id == id }) else { return }
        let previous = index > 0 ? rows[index - 1].id : nil
        let next = index + 1 < rows.count ? rows[index + 1].id : nil
        ticket = Ticket(item: rows.remove(at: index), index: index, previous: previous, next: next)
        redoItemID = nil
    }
}

public enum LocalDate {
    public static func nextWeek(from date: Date, in zone: TimeZone, variant: Variant) -> Date? {
        if variant == .broken { return date.addingTimeInterval(604_800) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(byAdding: .day, value: 7, to: date)
    }
}

public enum Archive {
    public struct Entry: Codable, Equatable {
        public let id: String
        public let text: String
        public var pinned: Bool
        public init(id: String, text: String, pinned: Bool = false) {
            self.id = id; self.text = text; self.pinned = pinned
        }
    }
    private struct ArchiveV1: Decodable {
        struct Row: Decodable { let id: String; let note: String }
        let notes: [Row]
    }
    public static func migrate(_ legacy: Data, variant: Variant) throws -> Data {
        let old = try JSONDecoder().decode(ArchiveV1.self, from: legacy)
        let kept: [ArchiveV1.Row]
        if variant == .broken {
            // A flawed importer assumes display text is a unique key.
            let idByText = Dictionary(old.notes.map { ($0.note, $0.id) },
                                      uniquingKeysWith: { _, newer in newer })
            kept = old.notes.filter { idByText[$0.note] == $0.id }
        } else {
            kept = old.notes
        }
        return try JSONEncoder().encode(kept.map { Entry(id: $0.id, text: $0.note) })
    }
}

public struct StoreAsset: Hashable {
    public let locale: String
    public let slot: String
    public let revision: String
    public init(_ locale: String, _ slot: String, _ revision: String) {
        self.locale = locale; self.slot = slot; self.revision = revision
    }
}

public enum ListingCheck {
    public static func issues(expected: [StoreAsset], observed: [StoreAsset],
                              variant: Variant = .repaired) -> [String] {
        let required = variant == .broken ? Array(expected.prefix(1)) : expected
        return issuesForSlots(expected: required, observed: observed)
    }

    private static func issuesForSlots(expected: [StoreAsset], observed: [StoreAsset]) -> [String] {
        expected.compactMap { item in
            let matches = observed.filter { $0.locale == item.locale && $0.slot == item.slot }
            let id = "\(item.locale) · \(item.slot)"
            guard matches.count == 1 else { return id + (matches.isEmpty ? ": missing" : ": ambiguous") }
            return matches[0].revision == item.revision ? nil : id + ": stale (\(matches[0].revision), expected \(item.revision))"
        }
    }
}

public struct FormValidation: Equatable {
    public enum FocusTarget: Equatable { case none, error }
    public private(set) var isInvalid = false
    public private(set) var errorMessage: String? = nil
    public private(set) var savedTitle: String? = nil
    public private(set) var focusTarget: FocusTarget = .none
    public private(set) var focusAttempt = 0
    public init() {}

    public mutating func submit(title: String, variant: Variant) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            isInvalid = true
            errorMessage = "Enter a title before saving."
            savedTitle = nil
            if variant == .repaired {
                focusTarget = .error
                focusAttempt += 1
            } else {
                focusTarget = .none
            }
        } else {
            isInvalid = false
            errorMessage = nil
            savedTitle = trimmed
            focusTarget = .none
        }
    }

    public mutating func reset() {
        self = FormValidation()
    }
}

public enum VoiceControlNames {
    /// Names Voice Control accepts for a control: the title on screen first (what people read and say),
    /// then other titles the control can show, then its VoiceOver label. Broken returns nil, so UIKit falls
    /// back to the label alone and the visible title cannot be spoken.
    public static func inputLabels(visibleTitle: String, otherTitles: [String] = [],
                                   accessibilityLabel: String, variant: Variant) -> [String]? {
        guard variant == .repaired else { return nil }
        var names: [String] = []
        for name in [visibleTitle] + otherTitles + [accessibilityLabel] where !names.contains(name) {
            names.append(name)
        }
        return names
    }
}

public struct RouteRequest: Equatable {
    public let recipeID: String
    public let preferredVariant: Variant?
    public init(recipeID: String, preferredVariant: Variant? = nil) {
        self.recipeID = recipeID
        self.preferredVariant = preferredVariant
    }
}

public enum RouteResolver {
    public static func parse(_ url: URL, allowedIDs: Set<String>) -> RouteRequest? {
        guard url.scheme?.lowercased() == "lumolab",
              url.host?.lowercased() == "recipe",
              url.pathComponents.count == 2 else { return nil }
        let candidate = url.pathComponents[1].lowercased()
        guard allowedIDs.contains(candidate) else { return nil }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let variantValue = items.first(where: { $0.name == "variant" })?.value?.lowercased()
        let preferred: Variant? = switch variantValue {
        case "broken": .broken
        case "repaired": .repaired
        default: nil
        }
        return RouteRequest(recipeID: candidate, preferredVariant: preferred)
    }

    public static func apply(_ request: RouteRequest, to currentPath: [String], variant: Variant = .repaired) -> [String] {
        if variant == .broken {
            // A naive router appends even when the same destination is already open.
            return currentPath + [request.recipeID]
        }
        return currentPath == [request.recipeID] ? currentPath : [request.recipeID]
    }
}
