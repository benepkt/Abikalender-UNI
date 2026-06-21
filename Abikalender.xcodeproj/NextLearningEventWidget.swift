import WidgetKit
import SwiftUI

// Schlanke Modelle für die Extension
struct ColorDataLite: Codable, Hashable {
    var red: Double, green: Double, blue: Double, opacity: Double
    var color: Color { Color(red: red, green: green, blue: blue, opacity: opacity) }
}

enum LearningTypeLite: String, Codable {
    case summary, practice, study
    var display: String {
        switch self {
        case .summary: return "Zus."
        case .practice: return "Üben"
        case .study: return "Lernen"
        }
    }
}

struct SubjectLite: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var color: ColorDataLite
}

struct LearningEventLite: Codable, Identifiable {
    var id: UUID
    var subject: SubjectLite
    var type: LearningTypeLite
    var date: Date
    var durationMinutes: Int
    var curriculumTopics: [String]
}

struct NextEventEntry: TimelineEntry {
    let date: Date
    let event: LearningEventLite?
}

struct NextEventProvider: TimelineProvider {
    func placeholder(in context: Context) -> NextEventEntry {
        NextEventEntry(date: Date(), event: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (NextEventEntry) -> ()) {
        completion(buildEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NextEventEntry>) -> ()) {
        let entry = buildEntry()
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func buildEntry() -> NextEventEntry {
        let events = SharedReader.readEvents()
        let upcoming = events.filter { $0.date > Date() }.sorted { $0.date < $1.date }
        return NextEventEntry(date: Date(), event: upcoming.first)
    }
}

// App-Group Reader für Widget
enum SharedReader {
    static let appGroupID = "group.com.abik"
    static let eventsKey = "learningEvents"

    static func readEvents() -> [LearningEventLite] {
        guard
            let defaults = UserDefaults(suiteName: appGroupID),
            let data = defaults.data(forKey: eventsKey)
        else { return [] }
        struct AppLearningEvent: Codable {
            var id: UUID
            var subject: SubjectLite
            var type: LearningTypeLite
            var date: Date
            var durationMinutes: Int
            var curriculumTopics: [String]
        }
        // Versuche die App-Struktur direkt zu decodieren; falls unterschiedliche Namen, hier ggf. Mapping anpassen.
        if let decoded = try? JSONDecoder().decode([AppLearningEvent].self, from: data) {
            return decoded.map { LearningEventLite(id: $0.id, subject: $0.subject, type: $0.type, date: $0.date, durationMinutes: $0.durationMinutes, curriculumTopics: $0.curriculumTopics) }
        }
        return []
    }
}

struct NextLearningEventWidgetEntryView: View {
    var entry: NextEventProvider.Entry

    var body: some View {
        if let e = entry.event {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Circle().fill(e.subject.color.color).frame(width: 10, height: 10)
                    Text(e.subject.name).font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text(timeRange(e)).font(.caption).foregroundStyle(.secondary)
                }
                Text(title(e))
                    .font(.headline.weight(.heavy))
                    .lineLimit(2)
                Text(e.type.display)
                    .font(.caption2.weight(.heavy))
                    .padding(.vertical, 3).padding(.horizontal, 6)
                    .background(.black.opacity(0.08))
                    .clipShape(Capsule())
            }
            .widgetURL(URL(string: "abik://event?id=\(e.id.uuidString)"))
            .padding()
        } else {
            Text("Keine anstehenden Lern‑Events")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding()
        }
    }

    private func title(_ e: LearningEventLite) -> String {
        if let t = e.curriculumTopics.first, !t.isEmpty { return t }
        return e.subject.name
    }
    private func timeRange(_ e: LearningEventLite) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        let start = f.string(from: e.date)
        let end = Calendar.current.date(byAdding: .minute, value: e.durationMinutes, to: e.date).map { f.string(from: $0) } ?? ""
        return "\(start)–\(end)"
    }
}

struct NextLearningEventWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NextLearningEventWidget", provider: NextEventProvider()) { entry in
            NextLearningEventWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Nächstes Lern‑Event")
        .description("Zeigt dein nächstes geplantes Lern‑Event.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

