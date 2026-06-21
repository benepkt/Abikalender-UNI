// WeeklyLearningStatsWidget.swift
import WidgetKit
import SwiftUI

struct WeeklyStatsEntry: TimelineEntry {
    let date: Date
    let stats: [LearningType: Int] // Minuten pro Typ
}

struct WeeklyStatsProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeeklyStatsEntry {
        WeeklyStatsEntry(date: Date(), stats: [:])
    }

    func getSnapshot(in context: Context, completion: @escaping (WeeklyStatsEntry) -> Void) {
        completion(WeeklyStatsEntry(date: Date(), stats: weekStats()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WeeklyStatsEntry>) -> Void) {
        let entry = WeeklyStatsEntry(date: Date(), stats: weekStats())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func weekStats() -> [LearningType: Int] {
        let events = SharedStore.readLearningEvents()
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: Date())
        let weekday = cal.component(.weekday, from: today)
        let diff = (weekday - cal.firstWeekday + 7) % 7
        let weekStart = cal.date(byAdding: .day, value: -diff, to: today) ?? today

        let weekEvents = events.filter { e in
            cal.isDate(e.date, equalTo: weekStart, toGranularity: .yearForWeekOfYear) &&
            cal.isDate(e.date, equalTo: weekStart, toGranularity: .weekOfYear)
        }

        var dict: [LearningType: Int] = [:]
        for e in weekEvents { dict[e.type, default: 0] += e.durationMinutes }
        return dict
    }
}

struct WeeklyStatsWidgetEntryView: View {
    let entry: WeeklyStatsEntry

    private func color(for type: LearningType) -> Color {
        switch type {
        case .summary: return Color(red: 1.00, green: 0.48, blue: 0.03)
        case .practice: return Color(red: 0.18, green: 0.74, blue: 0.45)
        case .study: return .blue
        }
    }

    var body: some View {
        let total = max(1, entry.stats.values.reduce(0, +))
        let perc: [(LearningType, Int)] = LearningType.allCases.map {
            let v = entry.stats[$0, default: 0]
            return ($0, Int((Double(v) / Double(total) * 100).rounded()))
        }

        VStack(alignment: .leading, spacing: 8) {
            Text("Diese Woche")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(perc, id: \.0.id) { (type, p) in
                    VStack(spacing: 4) {
                        Text(type.displayName)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(color(for: type))
                        Text("\(p)%")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundStyle(.primary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding()
        .widgetURL(URL(string: "abik://focus")) // Tap → Fokus starten
    }
}

struct WeeklyLearningStatsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WeeklyLearningStatsWidget", provider: WeeklyStatsProvider()) { entry in
            WeeklyStatsWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Wöchentliche Lernzeit")
        .description("Anteil deiner Lernzeit pro Typ in dieser Woche.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
