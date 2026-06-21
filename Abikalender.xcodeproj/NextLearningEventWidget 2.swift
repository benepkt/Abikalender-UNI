// NextLearningEventWidget.swift
import WidgetKit
import SwiftUI

struct NextEventEntry: TimelineEntry {
    let date: Date
    let event: LearningEvent?
}

struct NextEventProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextEventEntry {
        NextEventEntry(date: Date(), event: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextEventEntry) -> Void) {
        let entry = NextEventEntry(date: Date(), event: nextEvent())
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextEventEntry>) -> Void) {
        let entry = NextEventEntry(date: Date(), event: nextEvent())
        // Nächste Aktualisierung in 15 Minuten
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func nextEvent() -> LearningEvent? {
        let events = SharedStore.readLearningEvents()
        let now = Date()
        return events
            .filter { $0.date >= now }
            .sorted { $0.date < $1.date }
            .first
    }
}

struct NextEventWidgetEntryView: View {
    var entry: NextEventProvider.Entry

    var body: some View {
        if let e = entry.event {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Circle().fill(e.subject.color.color).frame(width: 10, height: 10)
                    Text(e.subject.name)
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Text(title(for: e))
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(timeRangeString(for: e))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .widgetURL(URL(string: "abik://event?id=\(e.id.uuidString)"))
            .padding()
            .background(.white.opacity(0.9))
        } else {
            VStack(alignment: .leading) {
                Text("Kein nächstes Event")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.secondary)
                Text("Tippe, um eins zu planen.")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary.opacity(0.7))
            }
            .widgetURL(URL(string: "abik://event"))
            .padding()
        }
    }

    private func title(for event: LearningEvent) -> String {
        if let t = event.curriculumTopics.first, !t.isEmpty { return t }
        return "\(event.type.displayName)"
    }

    private func timeRangeString(for event: LearningEvent) -> String {
        let cal = Calendar.current
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "HH:mm"
        let start = f.string(from: event.date)
        if let end = cal.date(byAdding: .minute, value: event.durationMinutes, to: event.date) {
            return "\(start) – \(f.string(from: end))"
        }
        return start
    }
}

struct NextLearningEventWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextLearningEventWidget", provider: NextEventProvider()) { entry in
            NextEventWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Nächstes Lern‑Event")
        .description("Zeigt dein nächstes geplantes Lern‑Event.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
