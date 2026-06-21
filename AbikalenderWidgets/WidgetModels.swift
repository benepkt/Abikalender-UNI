import Foundation
import SwiftUI

struct Subject: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var color: ColorData
    var isLK: Bool?
    var excludedTerms: [String]?
    var iconName: String?
    var notes: String?
    var room: String?
    var teacher: String?
}

struct ColorData: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var opacity: Double

    init(color: Color) {
        #if os(iOS)
        let uiColor = UIColor(color)
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        red = Double(r)
        green = Double(g)
        blue = Double(b)
        opacity = Double(a)
        #else
        red = 0
        green = 0.48
        blue = 1
        opacity = 1
        #endif
    }

    var color: Color {
        Color(red: red, green: green, blue: blue, opacity: opacity)
    }
}

struct LearningEvent: Codable, Identifiable {
    var id: UUID = UUID()
    var subject: Subject
    var type: LearningType
    var date: Date
    var durationMinutes: Int
    var curriculumTopics: [String]
    var checklist: [ChecklistItem]
    var notes: [Note]
}

enum LearningType: String, Codable, CaseIterable, Identifiable {
    case summary = "Writing Summary Notes"
    case practice = "Practicing / Exercises"
    case study = "Studying / Memorizing"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .summary: return "Zusammenf."
        case .practice: return "Üben"
        case .study: return "Lernen"
        }
    }
}

struct ChecklistItem: Codable, Identifiable {
    var id: UUID = UUID()
    var description: String
    var isCompleted: Bool
}

struct Note: Codable, Identifiable {
    var id: UUID = UUID()
    var eventID: UUID
    var type: NoteType
    var content: NoteContent
    var createdAt: Date
}

enum NoteType: String, Codable, CaseIterable, Identifiable {
    case handwritten
    case typed

    var id: String { rawValue }
}

enum NoteContent: Codable {
    case handwritten(Data)
    case typed(String)
}
