// SharedStore.swift
import Foundation
import WidgetKit

enum SharedStore {
    private static let suiteName = "group.com.abik"
    private static let eventsKey = "learningEvents"

    static func readLearningEvents() -> [LearningEvent] {
        guard
            let defaults = UserDefaults(suiteName: suiteName),
            let data = defaults.data(forKey: eventsKey),
            let decoded = try? JSONDecoder().decode([LearningEvent].self, from: data)
        else { return [] }
        return decoded
    }

    static func writeLearningEvents(_ events: [LearningEvent]) {
        guard let defaults = UserDefaults(suiteName: suiteName),
              let data = try? JSONEncoder().encode(events)
        else { return }
        defaults.set(data, forKey: eventsKey)
        // Widgets aktualisieren
        WidgetCenter.shared.reloadAllTimelines()
    }
}
