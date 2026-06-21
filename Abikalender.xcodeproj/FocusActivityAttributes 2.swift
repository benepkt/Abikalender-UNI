#if false
// Disabled duplicate to avoid “FocusActivityAttributes is ambiguous”
// Keep FocusActivityAttributes 2.swift as the canonical definition.

import ActivityKit
import Foundation

struct FocusActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var remainingSeconds: Int
        var isRunning: Bool
        var phase: String // "focus", "shortBreak", "longBreak"
    }

    // Static attributes
    var subjectName: String?
    var typeDisplay: String
    var tintHex: String
}
#endif
