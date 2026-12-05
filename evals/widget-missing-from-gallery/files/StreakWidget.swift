import WidgetKit
import SwiftUI

struct StreakEntry: TimelineEntry {
    let date: Date
    let streak: Int
}

struct StreakProvider: TimelineProvider {
    func placeholder(in context: Context) -> StreakEntry { StreakEntry(date: .now, streak: 3) }
    func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
        completion(StreakEntry(date: .now, streak: SharedStore.streak))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
        completion(Timeline(entries: [StreakEntry(date: .now, streak: SharedStore.streak)], policy: .never))
    }
}

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HabitWidget", provider: StreakProvider()) { entry in
            Text("🔥 \(entry.streak)").containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Streak")
        .supportedFamilies([.systemSmall])
    }
}
