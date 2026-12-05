import SwiftUI
import WidgetKit

struct ArchiveWidgetEntry: TimelineEntry { let date: Date }
struct ArchiveWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> ArchiveWidgetEntry { ArchiveWidgetEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (ArchiveWidgetEntry) -> Void) {
        completion(placeholder(in: context))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<ArchiveWidgetEntry>) -> Void) {
        completion(Timeline(entries: [placeholder(in: context)], policy: .never))
    }
}
@main
struct LabWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "lab-archive-link", provider: ArchiveWidgetProvider()) { _ in
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: "archivebox")
                Text("Open the archive lab").font(.headline)
                Text("Verify the route from a widget.").font(.caption)
            }
            .containerBackground(.fill.tertiary, for: .widget)
            .widgetURL(URL(string: "lumolab://recipe/archive"))
        }
        .configurationDisplayName("Lumo Lab Route")
        .description("Open the archive recipe from the Home Screen.")
        .supportedFamilies([.systemSmall])
    }
}

#Preview(as: .systemSmall) {
    LabWidget()
} timeline: {
    ArchiveWidgetEntry(date: .now)
}
