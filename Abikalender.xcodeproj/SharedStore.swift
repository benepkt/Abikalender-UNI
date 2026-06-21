import Foundation
import WidgetKit

enum SharedStore {
    static let appGroupID = "group.com.abik"
    static let eventsKey = "learningEvents"

    private static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    static func writeLearningEvents(_ events: [LearningEvent]) {
        guard let defaults else { return }
        if let data = try? JSONEncoder().encode(events) {
            defaults.set(data, forKey: eventsKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func readLearningEvents() -> [LearningEvent] {
        guard
            let defaults = UserDefaults(suiteName: appGroupID),
            let data = defaults.data(forKey: eventsKey),
            let decoded = try? JSONDecoder().decode([LearningEvent].self, from: data)
        else { return [] }
        return decoded
    }
}

