// FocusActivityAttributes.swift
import ActivityKit
import Foundation

@available(iOS 16.1, *)
struct FocusActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var remainingSeconds: Int
        var isRunning: Bool
        var phase: String // "focus", "shortBreak", "longBreak"
        var moduleDisplay: String
        var phaseDisplay: String
        var currentRound: Int
        var totalRounds: Int
        var timerStartDate: Date
        var timerEndDate: Date
        var countsDown: Bool
    }

    // Static attributes
    var subjectName: String?
    var typeDisplay: String
    var tintHex: String
}
