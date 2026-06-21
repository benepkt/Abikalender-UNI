import WidgetKit
import SwiftUI

// Reuse Lite models + SharedReader from NextLearningEventWidget.swift

struct WeeklyStatsEntry: TimelineEntry {
    let date: Date
    let minutesByType: [LearningTypeLite: Int]
    let total: Int
}

struct WeeklyStatsProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeeklyStatsEntry {
        WeeklyStatsEntry(date: Date(), minutesByType: [:], total: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (WeeklyStatsEntry) -> ()) {
        completion(buildEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeeklyStatsEntry>) -> ()) {
        let entry = buildEntry()
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func buildEntry() -> WeeklyStatsEntry {
        let events = SharedReader.readEvents()
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let now = Date()
        let weekEvents = events.filter {
            cal.isDate($0.date, equalTo: now, toGranularity: .weekOfYear) &&
            cal.isDate($0.date, equalTo: now, toGranularity: .year)
        }
        var dict: [LearningTypeLite: Int] = [:]
        for e in weekEvents {
            dict[e.type, default: 0] += e.durationMinutes
        }
        let total = dict.values.reduce(0, +)
        return WeeklyStatsEntry(date: Date(), minutesByType: dict, total: total)
    }
}

struct WeeklyLearningStatsWidgetEntryView: View {
    var entry: WeeklyStatsEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Woche")
                .font(.caption.weight(.heavy))
                .foregroundStyle(.secondary)
            if entry.total == 0 {
                Text("Noch keine Lernzeit")
                    .font(.headline.weight(.heavy))
                    .minimumScaleFactor(0.8)
            } else {
                HStack(spacing: 8) {
                    stat("Zus.", entry.minutesByType[.summary, default: 0], .orange)
                    stat("Üben", entry.minutesByType[.practice, default: 0], .green)
                    stat("Lernen", entry.minutesByType[.study, default: 0], .blue)
                }
            }
        }
        .padding()
        .widgetURL(URL(string: "abik://open?tab=statistics"))
    }

    private func stat(_ label: String, _ minutes: Int, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption2.weight(.heavy)).foregroundStyle(color)
            Text(minString(minutes)).font(.caption.weight(.heavy))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func minString(_ m: Int) -> String {
        if m < 60 { return "\(m) Min." }
        let h = m / 60, r = m % 60
        return r == 0 ? "\(h) Std" : "\(h) Std \(r) Min."
    }
}

struct WeeklyLearningStatsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WeeklyLearningStatsWidget", provider: WeeklyStatsProvider()) { entry in
            WeeklyLearningStatsWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Wöchentliche Lernzeit")
        .description("Zeigt deine Lernzeit nach Kategorien in dieser Woche.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

