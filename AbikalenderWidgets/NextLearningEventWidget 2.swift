// NextLearningEventWidget.swift
import WidgetKit
import SwiftUI

struct NextEventEntry: TimelineEntry {
    let date: Date
    let event: LearningEvent?
}

struct NextEventProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextEventEntry {
        NextEventEntry(date: Date(), event: sampleEvent())
    }

    func getSnapshot(in context: Context, completion: @escaping (NextEventEntry) -> Void) {
        let entry = NextEventEntry(date: Date(), event: nextEvent() ?? sampleEvent())
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextEventEntry>) -> Void) {
        let entry = NextEventEntry(date: Date(), event: nextEvent())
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

    private func sampleEvent() -> LearningEvent {
        let subject = Subject(name: "Englisch", color: .init(color: .blue))
        return LearningEvent(
            subject: subject,
            type: .summary,
            date: Calendar.current.date(bySettingHour: 13, minute: 0, second: 0, of: Date()) ?? Date(),
            durationMinutes: 30,
            curriculumTopics: ["Zusammenfassung"],
            checklist: [],
            notes: []
        )
    }
}

struct NextEventWidgetEntryView: View {
    var entry: NextEventProvider.Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallLayout
            case .systemMedium:
                mediumLayout
            case .accessoryRectangular:
                accessoryRectangular
            default:
                smallLayout
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // MARK: - Small (kompakt, keine Deko)

    private var smallLayout: some View {
        Group {
            if let e = entry.event {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Circle().fill(e.subject.color.color).frame(width: 8, height: 8)
                        Text(e.subject.name)
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 0)
                        TinyTypePill(type: e.type)
                    }

                    Text(title(for: e))
                        .font(.system(size: 14.5, weight: .heavy, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.secondary)
                        Text(timeRangeString(for: e))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Spacer()
                    }
                }
                .padding(10)
                .widgetURL(URL(string: "abik://event?id=\(e.id.uuidString)"))
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Kein Event")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text("Tippe zum Planen")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary.opacity(0.8))
                }
                .padding(10)
                .widgetURL(URL(string: "abik://event"))
            }
        }
    }

    // MARK: - Medium (luftiger, mit Footer)

    private var mediumLayout: some View {
        Group {
            if let e = entry.event {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Circle().fill(e.subject.color.color).frame(width: 10, height: 10)
                        Text(e.subject.name)
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        TypePill(type: e.type)
                    }
                    Text(title(for: e))
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    HStack(spacing: 8) {
                        Image(systemName: "clock")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.secondary)
                        Text(timeRangeString(for: e))
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Spacer()
                    }

                    Spacer(minLength: 0)

                    HStack(spacing: 6) {
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text("Öffnen")
                            .font(.system(size: 12, weight: .heavy, design: .rounded))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                }
                .padding(12)
                .widgetURL(URL(string: "abik://event?id=\(e.id.uuidString)"))
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Kein nächstes Event")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text("Tippe, um eins zu planen.")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary.opacity(0.75))
                }
                .padding(12)
                .widgetURL(URL(string: "abik://event"))
            }
        }
    }

    // MARK: - Accessory (Lock Screen)

    @ViewBuilder
    var accessoryRectangular: some View {
        if let e = entry.event {
            HStack(spacing: 6) {
                Circle().fill(e.subject.color.color).frame(width: 6, height: 6)
                Text(title(for: e))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(timeRangeString(for: e))
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        } else {
            Text("Kein Event")
        }
    }

    // MARK: - Helpers

    private func title(for event: LearningEvent) -> String {
        if let t = event.curriculumTopics.first, !t.isEmpty { return t }
        return event.type.displayName
    }

    private func timeRangeString(for event: LearningEvent) -> String {
        let cal = Calendar.current
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "HH:mm"
        let start = f.string(from: event.date)
        if let end = cal.date(byAdding: .minute, value: event.durationMinutes, to: event.date) {
            return "\(start)–\(f.string(from: end))"
        }
        return start
    }
}

private struct TinyTypePill: View {
    let type: LearningType
    var body: some View {
        Text(type.displayName)
            .font(.system(size: 9.5, weight: .heavy, design: .rounded))
            .padding(.vertical, 2)
            .padding(.horizontal, 6)
            .foregroundStyle(color)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }
    private var color: Color {
        switch type {
        case .summary: return .orange
        case .practice: return .green
        case .study: return .blue
        }
    }
}

private struct TypePill: View {
    let type: LearningType
    var body: some View {
        Text(type.displayName)
            .font(.system(size: 10.5, weight: .heavy, design: .rounded))
            .padding(.vertical, 3)
            .padding(.horizontal, 8)
            .foregroundStyle(color)
            .background(color.opacity(0.14))
            .clipShape(Capsule())
    }
    private var color: Color {
        switch type {
        case .summary: return .orange
        case .practice: return .green
        case .study: return .blue
        }
    }
}

struct NextLearningEventWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextLearningEventWidget", provider: NextEventProvider()) { entry in
            NextEventWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Nächstes Lern‑Event")
        .description("Zeigt dein nächstes geplantes Lern‑Event.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
