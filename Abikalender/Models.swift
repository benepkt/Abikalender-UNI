import Foundation
import SwiftUI

// MARK: - User

struct User: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var state: FederalState
    var schoolLevel: SchoolLevel
    var subjects: [Subject]
    var learningGoal: String?
}

// MARK: - Federal State

enum FederalState: String, Codable, CaseIterable, Identifiable {
    case hesse = "Hesse"
    case badenWuerttemberg = "Baden-Württemberg"
    case bavaria = "Bayern"
    case berlin = "Berlin"
    case brandenburg = "Brandenburg"
    case bremen = "Bremen"
    case hamburg = "Hamburg"
    case lowerSaxony = "Niedersachsen"
    case mecklenburgVorpommern = "Mecklenburg-Vorpommern"
    case northRhineWestphalia = "Nordrhein-Westfalen"
    case rhinelandPalatinate = "Rheinland-Pfalz"
    case saarland = "Saarland"
    case saxony = "Sachsen"
    case saxonyAnhalt = "Sachsen-Anhalt"
    case schleswigHolstein = "Schleswig-Holstein"
    case thuringia = "Thüringen"

    var id: String { rawValue }

    var displayName: String {
        rawValue == "Hesse" ? "Hessen" : rawValue
    }
}

// MARK: - School Level

enum SchoolLevel: String, Codable, CaseIterable, Identifiable {
    case middleSchool = "Mittelstufe"
    case upperSchool = "Oberstufe"
    case qPhase = "Q-Phase"
    case abitur = "Abitur"

    var id: String { rawValue }
}

// MARK: - Subject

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

// Store SwiftUI Color as Codable
struct ColorData: Codable, Hashable {
    var red: Double
    var green: Double
    var blue: Double
    var opacity: Double

    init(color: Color) {
        let uiColor = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        red = Double(r)
        green = Double(g)
        blue = Double(b)
        opacity = Double(a)
    }

    var color: Color {
        Color(red: red, green: green, blue: blue, opacity: opacity)
    }

    static let defaultColors: [ColorData] = [
        ColorData(color: .blue),
        ColorData(color: .green),
        ColorData(color: .orange),
        ColorData(color: .red),
        ColorData(color: .purple)
    ]
}

// MARK: - Exam

struct Exam: Codable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var subject: Subject
    var date: Date
}

// MARK: - Learning Event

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

// MARK: - Learning Type

enum LearningType: String, Codable, CaseIterable, Identifiable {
    case summary = "Writing Summary Notes"
    case practice = "Practicing / Exercises"
    case study = "Studying / Memorizing"

    var id: String { rawValue }

    var colorShade: Color {
        switch self {
        case .summary: return .yellow.opacity(0.6)
        case .practice: return .green.opacity(0.6)
        case .study: return .blue.opacity(0.6)
        }
    }
}

// Globaler Anzeigename für alle Views
extension LearningType {
    var displayName: String {
        switch self {
        case .summary: return "Zusammenf."
        case .practice: return "Üben"
        case .study: return "Lernen"
        }
    }
}

// MARK: - Checklist Item

struct ChecklistItem: Codable, Identifiable {
    var id: UUID = UUID()
    var description: String
    var isCompleted: Bool
}

// MARK: - Note (Handwritten/Typed)

struct Note: Codable, Identifiable {
    var id: UUID = UUID()
    var eventID: UUID
    var type: NoteType
    var content: NoteContent
    var createdAt: Date
}

enum NoteType: String, Codable, CaseIterable, Identifiable {
    case handwritten, typed
    var id: String { rawValue }
}

enum NoteContent: Codable {
    case handwritten(Data)
    case typed(String)
}

// MARK: - Terms (Q-Phase)

enum Term: String, Codable, CaseIterable, Identifiable {
    case q1 = "Q1"
    case q2 = "Q2"
    case q3 = "Q3"
    case q4 = "Q4"
    case abi = "Abi"
    var id: String { rawValue }
}

// MARK: - Grades

enum GradeType: String, Codable, CaseIterable, Identifiable {
    case exam = "Klausur"
    case test = "Test / Ex"
    case oral = "Mündlich"
    case presentation = "Präsentation"
    case other = "Sonstiges"
    var id: String { rawValue }
}

/// Deutsche Abitur-Punkte: 15 bis 00 (Hessen System)
enum GermanGrade: String, Codable, CaseIterable, Identifiable {
    case p15 = "15"
    case p14 = "14"
    case p13 = "13"
    case p12 = "12"
    case p11 = "11"
    case p10 = "10"
    case p09 = "09"
    case p08 = "08"
    case p07 = "07"
    case p06 = "06"
    case p05 = "05"
    case p04 = "04"
    case p03 = "03"
    case p02 = "02"
    case p01 = "01"
    case p00 = "00"

    var id: String { rawValue }

    /// Punktwert als Zahl
    var numericValue: Double {
        Double(self.rawValue) ?? 0.0
    }

    /// Die entsprechende Note als Text (z.B. "1+")
    var gradeLabel: String {
        switch self {
        case .p15: return "1+"
        case .p14: return "1"
        case .p13: return "1-"
        case .p12: return "2+"
        case .p11: return "2"
        case .p10: return "2-"
        case .p09: return "3+"
        case .p08: return "3"
        case .p07: return "3-"
        case .p06: return "4+"
        case .p05: return "4"
        case .p04: return "4-"
        case .p03: return "5+"
        case .p02: return "5"
        case .p01: return "5-"
        case .p00: return "6"
        }
    }

    /// Farbe basierend auf den Punkten: 13-15 grün, 10-12 hellgrün, 7-9 gelb, 4-6 orange, 1-3 rot, 0 dunkelrot
    var color: Color {
        switch numericValue {
        case 13...15: return Color(red: 0.18, green: 0.74, blue: 0.45)
        case 10...12: return Color(red: 0.38, green: 0.72, blue: 0.30)
        case 7...9:   return Color(red: 1.00, green: 0.72, blue: 0.10)
        case 4...6:   return Color(red: 1.00, green: 0.48, blue: 0.03)
        case 1...3:   return Color(red: 0.95, green: 0.25, blue: 0.10)
        default:      return Color(red: 0.85, green: 0.10, blue: 0.10)
        }
    }
}

struct GradeEntry: Codable, Identifiable {
    var id: UUID = UUID()
    var subjectId: UUID
    var term: Term
    var date: Date
    var type: GradeType
    var grade: GermanGrade
    var weight: Double
    var note: String?

    // Legacy-Kompatibilität: falls alte Daten (Punkte 0-15) vorliegen
    // Wird beim Decode ignoriert – neue Einträge nutzen grade
    var valuePointsOrGrade: Double? = nil
}

// MARK: - Home Widget

enum HomeWidgetType: String, Codable, CaseIterable, Identifiable {
    case upcomingEvents  = "Nächste Ereignisse"
    case recentGrades    = "Letzte Noten"
    case weekStats       = "Wochenstats"
    case focusShortcut   = "Focus Shortcut"
    var id: String { rawValue }

    var icon: String {
        switch self {
        case .upcomingEvents:  return "calendar"
        case .recentGrades:    return "star.fill"
        case .weekStats:       return "chart.bar.xaxis"
        case .focusShortcut:   return "timer"
        }
    }
}

// MARK: - Oral Participation

enum OralType: String, Codable, CaseIterable, Identifiable {
    case positive = "👍"
    case star = "⭐"
    case neutral = "—"
    case negative = "👎"
    
    var id: String { rawValue }
    
    var color: Color {
        switch self {
        case .positive: return .green
        case .star: return .yellow
        case .neutral: return .gray
        case .negative: return .red
        }
    }
}

struct OralEntry: Codable, Identifiable {
    var id: UUID = UUID()
    var subjectId: UUID
    var term: Term
    var date: Date
    var type: OralType
    var comment: String?
}

// MARK: - Timetable

enum WeekType: String, Codable, CaseIterable, Identifiable {
    case a = "A"
    case b = "B"
    var id: String { rawValue }
}

struct TimetableEntry: Codable, Identifiable {
    var id: UUID = UUID()
    var subjectId: UUID
    var weekday: Int // 1 = Sunday, 2 = Monday, ... 7 = Saturday (Calendar component)
    var startTime: Date // Only time components are used
    var endTime: Date   // Only time components are used
    var weekType: WeekType? // nil means every week
    var room: String?
    var isBreak: Bool?
}

// MARK: - Abi Exam Entry

struct AbiExamEntry: Codable, Identifiable {
    var id: UUID = UUID()
    var subjectId: UUID
    var points: Int // 0-15 Punkte
    var multiplier: Int = 4 // z.B. 4-fache Wertung
}
