#if false
// Disabled duplicate to avoid “EventActivityAttributes is ambiguous”
// Keep EventActivityAttributes.swift as the canonical definition.

import ActivityKit
import Foundation

struct EventActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var secondsUntilStart: Int
        var started: Bool
    }

    // Static attributes
    var eventID: UUID
    var subjectName: String
    var typeDisplay: String
    var startDate: Date
    var tintHex: String
}
#endif
