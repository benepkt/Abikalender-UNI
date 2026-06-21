import ActivityKit
import Foundation

@available(iOS 16.1, *)
struct EventActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var secondsUntilStart: Int
        var started: Bool
    }

    var eventID: UUID
    var subjectName: String
    var typeDisplay: String
    var startDate: Date
    var tintHex: String
}
