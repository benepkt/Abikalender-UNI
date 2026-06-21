import Foundation
import ActivityKit
import SwiftUI

@available(iOS 16.1, *)
struct EventActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var secondsUntilStart: Int // can be 0 at start
        var started: Bool
    }

    var subjectName: String
    var typeDisplay: String
    var startDate: Date
    var tintHex: String
}

