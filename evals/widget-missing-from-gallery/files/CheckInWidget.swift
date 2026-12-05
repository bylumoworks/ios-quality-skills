import WidgetKit
import SwiftUI
import AppIntents

struct CheckInIntent: AppIntent {
    static let title: LocalizedStringResource = "Check In"
    func perform() async throws -> some IntentResult {
        let count = UserDefaults.standard.integer(forKey: "checkins")
        UserDefaults.standard.set(count + 1, forKey: "checkins")
        return .result()
    }
}

struct CheckInEntry: TimelineEntry {
    let date: Date
    let checkins: Int
}

struct CheckInProvider: TimelineProvider {
    func placeholder(in context: Context) -> CheckInEntry { CheckInEntry(date: .now, checkins: 0) }
    func getSnapshot(in context: Context, completion: @escaping (CheckInEntry) -> Void) {
        completion(CheckInEntry(date: .now, checkins: SharedStore.checkins))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<CheckInEntry>) -> Void) {
        completion(Timeline(entries: [CheckInEntry(date: .now, checkins: SharedStore.checkins)], policy: .never))
    }
}

struct CheckInWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HabitWidget", provider: CheckInProvider()) { entry in
            VStack {
                Text("\(entry.checkins) check-ins")
                Button(intent: CheckInIntent()) { Image(systemName: "checkmark.circle") }
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Check In")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

#Preview(as: .systemSmall) {
    CheckInWidget()
} timeline: {
    CheckInEntry(date: .now, checkins: 4)
}
