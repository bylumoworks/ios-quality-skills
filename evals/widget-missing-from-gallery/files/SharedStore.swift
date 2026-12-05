import Foundation

// Shared between the app target and the widget extension.
enum SharedStore {
    static let defaults = UserDefaults(suiteName: "group.com.example.habits")!
    static var streak: Int { defaults.integer(forKey: "streak") }
    static var checkins: Int { defaults.integer(forKey: "checkins") }
}
