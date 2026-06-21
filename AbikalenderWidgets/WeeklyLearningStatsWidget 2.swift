// WeeklyLearningStatsWidget.swift
import WidgetKit
import SwiftUI

struct WeeklyStatsEntry: TimelineEntry {
    let date: Date
    let stats: [LearningType: Int] // Minuten pro Typ
}

struct WeeklyStatsProvider: TimelineProvider {
    func placeholder(in context: Context) -> WeeklyStatsEntry {
        WeeklyStatsEntry(date: Date(), stats: sampleStats())
    }

    func getSnapshot(in context: Context, completion: @escaping (WeeklyStatsEntry) -> Void) {
        completion(WeeklyStatsEntry(date: Date(), stats: weekStats().isEmpty ? sampleStats() : weekStats()))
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

    private func sampleStats() -> [LearningType: Int] {
        [.summary: 90, .practice: 45, .study: 0]
    }
}

struct WeeklyStatsWidgetEntryView: View {
    let entry: WeeklyStatsEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallLayout
            case .systemMedium:
                mediumLayout
            default:
                smallLayout
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
        .widgetURL(URL(string: "abik://focus"))
    }

    // MARK: - Small (reduziert, keine Footer‑Zeile)

    private var smallLayout: some View {
        let total = max(1, entry.stats.values.reduce(0, +))
        let rows: [(LearningType, Int, Double)] = LearningType.allCases.map {
            let minutes = entry.stats[$0, default: 0]
            let fraction = Double(minutes) / Double(total)
            return ($0, minutes, fraction)
        }

        return VStack(alignment: .leading, spacing: 6) {
            Text("Diese Woche")
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.secondary)

            VStack(spacing: 6) {
                ForEach(rows, id: \.0.id) { (type, minutes, fraction) in
                    HStack(spacing: 8) {
                        // farbiger Punkt + Label kompakt
                        HStack(spacing: 5) {
                            Circle().fill(color(for: type)).frame(width: 6, height: 6)
                            Text(type.displayName)
                                .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                                .foregroundStyle(color(for: type))
                                .lineLimit(1)
                                .frame(width: 62, alignment: .leading)
                        }

                        // kurze Progress‑Bar
                        ProgressBar(tint: color(for: type), fraction: fraction)
                            .frame(height: 6)

                        // Minuten kompakt
                        Text(minString(minutes))
                            .font(.system(size: 10.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .frame(width: 46, alignment: .trailing)
                    }
                }
            }
        }
        .padding(10)
    }

    // MARK: - Medium (luftiger, mit Tages‑Schnitt)

    private var mediumLayout: some View {
        let total = max(1, entry.stats.values.reduce(0, +))
        let rows: [(LearningType, Int, Double)] = LearningType.allCases.map {
            let minutes = entry.stats[$0, default: 0]
            let fraction = Double(minutes) / Double(total)
            return ($0, minutes, fraction)
        }

        return VStack(alignment: .leading, spacing: 10) {
            Text("Diese Woche")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                ForEach(rows, id: \.0.id) { (type, minutes, fraction) in
                    HStack(spacing: 10) {
                        Text(type.displayName)
                            .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(color(for: type))
                            .frame(width: 70, alignment: .leading)

                        ProgressBar(tint: color(for: type), fraction: fraction)
                            .frame(height: 8)

                        Text(minString(minutes))
                            .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                            .frame(width: 58, alignment: .trailing)
                    }
                }
            }

            let avg = dailyAverage(from: entry.stats)
            HStack(spacing: 6) {
                Image(systemName: "timer")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
                Text("Schnitt: \(minString(avg)) / Tag")
                    .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.top, 2)
        }
        .padding(12)
    }

    // MARK: - Helpers

    private func color(for type: LearningType) -> Color {
        switch type {
        case .summary: return Color(red: 1.00, green: 0.48, blue: 0.03)
        case .practice: return Color(red: 0.18, green: 0.74, blue: 0.45)
        case .study: return .blue
        }
    }

    private func minString(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) Min" }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? "\(h) Std" : "\(h) Std \(m) Min"
    }

    private func dailyAverage(from stats: [LearningType: Int]) -> Int {
        let total = stats.values.reduce(0, +)
        guard total > 0 else { return 0 }
        return Int((Double(total) / 7.0).rounded())
    }
}

private struct ProgressBar: View {
    let tint: Color
    let fraction: Double // 0...1

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.black.opacity(0.08))
                Capsule().fill(tint.opacity(0.9))
                    .frame(width: max(3, geo.size.width * max(0, min(1, fraction))))
            }
        }
    }
}

struct WeeklyLearningStatsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WeeklyLearningStatsWidget", provider: WeeklyStatsProvider()) { entry in
            WeeklyStatsWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Wöchentliche Lernzeit")
        .description("Anteil und Minuten je Typ in dieser Woche.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
