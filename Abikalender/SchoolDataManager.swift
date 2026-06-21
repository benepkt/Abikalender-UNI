import Foundation
import SwiftUI
import Combine

class SchoolDataManager: ObservableObject {
    static let shared = SchoolDataManager()
    
    @Published var grades: [GradeEntry] = []
    @Published var oralEntries: [OralEntry] = []
    @Published var timetable: [TimetableEntry] = []
    @Published var userSubjects: [Subject] = []
    @Published var exams: [Exam] = []
    @Published var abiExams: [AbiExamEntry] = []
    @Published var learningEvents: [LearningEvent] = []
    
    init() {
        loadData()
    }
    
    func loadData() {
        if let data = UserDefaults.standard.data(forKey: "userProfile"),
           let user = try? JSONDecoder().decode(User.self, from: data) {
            userSubjects = user.subjects
        }
        
        if let data = UserDefaults.standard.data(forKey: "school_grades"),
           let decoded = try? JSONDecoder().decode([GradeEntry].self, from: data) {
            grades = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: "school_oral"),
           let decoded = try? JSONDecoder().decode([OralEntry].self, from: data) {
            oralEntries = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: "school_timetable"),
           let decoded = try? JSONDecoder().decode([TimetableEntry].self, from: data) {
            timetable = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: "school_exams"),
           let decoded = try? JSONDecoder().decode([Exam].self, from: data) {
            exams = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: "school_abiexams"),
           let decoded = try? JSONDecoder().decode([AbiExamEntry].self, from: data) {
            abiExams = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: "learningEvents"),
           let decoded = try? JSONDecoder().decode([LearningEvent].self, from: data) {
            learningEvents = decoded
        }
    }
    
    // MARK: - Saving
    
    func saveGrades() {
        if let encoded = try? JSONEncoder().encode(grades) {
            UserDefaults.standard.set(encoded, forKey: "school_grades")
        }
    }
    
    func saveOralEntries() {
        if let encoded = try? JSONEncoder().encode(oralEntries) {
            UserDefaults.standard.set(encoded, forKey: "school_oral")
        }
    }
    
    func saveTimetable() {
        if let encoded = try? JSONEncoder().encode(timetable) {
            UserDefaults.standard.set(encoded, forKey: "school_timetable")
        }
    }
    
    func saveExams() {
        if let encoded = try? JSONEncoder().encode(exams) {
            UserDefaults.standard.set(encoded, forKey: "school_exams")
        }
    }
    
    func saveAbiExams() {
        if let encoded = try? JSONEncoder().encode(abiExams) {
            UserDefaults.standard.set(encoded, forKey: "school_abiexams")
        }
    }
    
    func saveLearningEvents() {
        if let encoded = try? JSONEncoder().encode(learningEvents) {
            UserDefaults.standard.set(encoded, forKey: "learningEvents")
        }
    }
    
    func saveUserSubjects() {
        if let data = UserDefaults.standard.data(forKey: "userProfile"),
           var user = try? JSONDecoder().decode(User.self, from: data) {
            user.subjects = userSubjects
            if let encoded = try? JSONEncoder().encode(user) {
                UserDefaults.standard.set(encoded, forKey: "userProfile")
            }
        }
    }

    // MARK: - Mockup Mode

    private static let mockupBackupPrefix = "mockup.backup."
    private static let mockupBackupMarkerKey = "mockup.backup.exists"

    private static let mockupStorageKeys = [
        "userProfile",
        "school_grades",
        "school_oral",
        "school_timetable",
        "school_exams",
        "school_abiexams",
        "learningEvents",
        "examDates",
        "subjectNotes",
        "homeWidgets",
        "abiturModeEnabled",
        "abiDoubleWeightLKs",
        "gradeWrittenWeightPercent",
        "hasOnboarded"
    ]

    func enableMockupMode() {
        backupCurrentDataForMockupIfNeeded()
        installMockupData()
    }

    func disableMockupMode() {
        restoreMockupBackup()
    }

    private func backupCurrentDataForMockupIfNeeded() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: Self.mockupBackupMarkerKey) else { return }

        for key in Self.mockupStorageKeys {
            let backupKey = Self.mockupBackupPrefix + key
            if let value = defaults.object(forKey: key) {
                defaults.set(value, forKey: backupKey)
            } else {
                defaults.removeObject(forKey: backupKey)
            }
        }
        defaults.set(true, forKey: Self.mockupBackupMarkerKey)
    }

    private func restoreMockupBackup() {
        let defaults = UserDefaults.standard

        for key in Self.mockupStorageKeys {
            let backupKey = Self.mockupBackupPrefix + key
            if let value = defaults.object(forKey: backupKey) {
                defaults.set(value, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
            defaults.removeObject(forKey: backupKey)
        }

        defaults.removeObject(forKey: Self.mockupBackupMarkerKey)
        defaults.set(false, forKey: "mockupModeEnabled")
        loadData()
        NotificationCenter.default.post(name: Notification.Name("learningEventsDidChange"), object: nil)
    }

    private func installMockupData() {
        let defaults = UserDefaults.standard
        let now = Date()
        let calendar = Calendar.current

        let deutsch = Subject(name: "Deutsch", color: ColorData(color: Color(red: 1.00, green: 0.48, blue: 0.03)), isLK: true, excludedTerms: nil, iconName: "pencil", notes: "Expressionismus, Faust, Sprache und Medien", room: "A204", teacher: "Frau Keller")
        let mathe = Subject(name: "Mathematik", color: ColorData(color: .blue), isLK: true, excludedTerms: nil, iconName: "function", notes: "Analysis und Stochastik wiederholen", room: "B112", teacher: "Herr Weber")
        let englisch = Subject(name: "Englisch", color: ColorData(color: .purple), isLK: false, excludedTerms: nil, iconName: "text.bubble.fill", notes: "Globalisation, Shakespeare, dystopian fiction", room: "C018", teacher: "Ms. Hartmann")
        let bio = Subject(name: "Biologie", color: ColorData(color: Color(red: 0.18, green: 0.74, blue: 0.45)), isLK: false, excludedTerms: nil, iconName: "leaf.fill", notes: "Neurobiologie und Ökologie", room: "N203", teacher: "Herr Brandt")
        let geschichte = Subject(name: "Geschichte", color: ColorData(color: .brown), isLK: false, excludedTerms: nil, iconName: "building.columns.fill", notes: "Kalter Krieg, Weimar, Nationalsozialismus", room: "A101", teacher: "Frau Neumann")
        let kunst = Subject(name: "Kunst", color: ColorData(color: .pink), isLK: false, excludedTerms: nil, iconName: "paintbrush.fill", notes: "Portfolio fertigstellen", room: "K02", teacher: "Herr Lenz")
        let subjects = [deutsch, mathe, englisch, bio, geschichte, kunst]

        let user = User(
            name: "Bene",
            state: .hesse,
            schoolLevel: .abitur,
            subjects: subjects,
            learningGoal: "Abi 1,0"
        )

        if let data = try? JSONEncoder().encode(user) {
            defaults.set(data, forKey: "userProfile")
        }

        var demoGrades: [GradeEntry] = []
        let highGrades: [GermanGrade] = [.p15, .p14, .p15, .p15]
        for (subjectIndex, subject) in subjects.enumerated() {
            for (termIndex, term) in [Term.q1, .q2, .q3, .q4].enumerated() {
                let written = highGrades[(subjectIndex + termIndex) % highGrades.count]
                let oral = highGrades[(subjectIndex + termIndex + 1) % highGrades.count]
                demoGrades.append(GradeEntry(subjectId: subject.id, term: term, date: calendar.date(byAdding: .day, value: -28 + termIndex * 8 + subjectIndex, to: now) ?? now, type: .exam, grade: written, weight: 1, note: "Klausur \(term.rawValue)"))
                demoGrades.append(GradeEntry(subjectId: subject.id, term: term, date: calendar.date(byAdding: .day, value: -18 + termIndex * 8 + subjectIndex, to: now) ?? now, type: .oral, grade: oral, weight: 1, note: "Aktive Mitarbeit"))
            }
        }

        let oralEntries: [OralEntry] = [
            OralEntry(subjectId: deutsch.id, term: .q4, date: calendar.date(byAdding: .day, value: -1, to: now) ?? now, type: .star, comment: "Sehr starke Analyse im Unterricht"),
            OralEntry(subjectId: mathe.id, term: .q4, date: now, type: .positive, comment: "Gute Lösung an der Tafel"),
            OralEntry(subjectId: englisch.id, term: .q4, date: calendar.date(byAdding: .day, value: -2, to: now) ?? now, type: .star, comment: "Souveräne Diskussion"),
            OralEntry(subjectId: bio.id, term: .q4, date: calendar.date(byAdding: .day, value: -3, to: now) ?? now, type: .positive, comment: "Saubere Erklärung")
        ]

        let timetableEntries: [TimetableEntry] = [
            TimetableEntry(subjectId: deutsch.id, weekday: 2, startTime: mockupTime(hour: 8, minute: 0), endTime: mockupTime(hour: 9, minute: 30), weekType: nil, room: "A204", isBreak: nil),
            TimetableEntry(subjectId: deutsch.id, weekday: 2, startTime: mockupTime(hour: 9, minute: 30), endTime: mockupTime(hour: 9, minute: 50), weekType: nil, room: nil, isBreak: true),
            TimetableEntry(subjectId: mathe.id, weekday: 2, startTime: mockupTime(hour: 9, minute: 50), endTime: mockupTime(hour: 11, minute: 20), weekType: nil, room: "B112", isBreak: nil),
            TimetableEntry(subjectId: englisch.id, weekday: 3, startTime: mockupTime(hour: 8, minute: 0), endTime: mockupTime(hour: 9, minute: 30), weekType: nil, room: "C018", isBreak: nil),
            TimetableEntry(subjectId: bio.id, weekday: 3, startTime: mockupTime(hour: 11, minute: 40), endTime: mockupTime(hour: 13, minute: 10), weekType: nil, room: "N203", isBreak: nil),
            TimetableEntry(subjectId: geschichte.id, weekday: 4, startTime: mockupTime(hour: 8, minute: 0), endTime: mockupTime(hour: 9, minute: 30), weekType: nil, room: "A101", isBreak: nil),
            TimetableEntry(subjectId: kunst.id, weekday: 5, startTime: mockupTime(hour: 10, minute: 0), endTime: mockupTime(hour: 11, minute: 30), weekType: nil, room: "K02", isBreak: nil),
            TimetableEntry(subjectId: mathe.id, weekday: 6, startTime: mockupTime(hour: 8, minute: 0), endTime: mockupTime(hour: 9, minute: 30), weekType: nil, room: "B112", isBreak: nil)
        ]

        let learningEvents: [LearningEvent] = [
            LearningEvent(subject: deutsch, type: .study, date: calendar.date(byAdding: .day, value: 0, to: now) ?? now, durationMinutes: 65, curriculumTopics: ["Faust", "Interpretation"], checklist: [], notes: []),
            LearningEvent(subject: mathe, type: .practice, date: calendar.date(byAdding: .day, value: -1, to: now) ?? now, durationMinutes: 50, curriculumTopics: ["Analysis"], checklist: [], notes: []),
            LearningEvent(subject: englisch, type: .summary, date: calendar.date(byAdding: .day, value: -2, to: now) ?? now, durationMinutes: 45, curriculumTopics: ["Globalisation"], checklist: [], notes: []),
            LearningEvent(subject: bio, type: .study, date: calendar.date(byAdding: .day, value: -3, to: now) ?? now, durationMinutes: 70, curriculumTopics: ["Neurobiologie"], checklist: [], notes: []),
            LearningEvent(subject: geschichte, type: .practice, date: calendar.date(byAdding: .day, value: -4, to: now) ?? now, durationMinutes: 35, curriculumTopics: ["Weimar"], checklist: [], notes: [])
        ]

        let exams: [Exam] = [
            Exam(name: "Abiturprüfung", subject: deutsch, date: calendar.date(byAdding: .day, value: 8, to: now) ?? now),
            Exam(name: "Abiturprüfung", subject: mathe, date: calendar.date(byAdding: .day, value: 14, to: now) ?? now),
            Exam(name: "Abiturprüfung", subject: englisch, date: calendar.date(byAdding: .day, value: 21, to: now) ?? now),
            Exam(name: "Abiturprüfung", subject: bio, date: calendar.date(byAdding: .day, value: 29, to: now) ?? now),
            Exam(name: "Mündliche Prüfung", subject: geschichte, date: calendar.date(byAdding: .day, value: 38, to: now) ?? now)
        ]

        let abiEntries = [
            AbiExamEntry(subjectId: deutsch.id, points: 15, multiplier: 4),
            AbiExamEntry(subjectId: mathe.id, points: 15, multiplier: 4),
            AbiExamEntry(subjectId: englisch.id, points: 15, multiplier: 4),
            AbiExamEntry(subjectId: bio.id, points: 15, multiplier: 4),
            AbiExamEntry(subjectId: geschichte.id, points: 15, multiplier: 4)
        ]

        self.grades = demoGrades
        self.oralEntries = oralEntries
        self.timetable = timetableEntries
        self.userSubjects = subjects
        self.exams = exams
        self.abiExams = abiEntries
        self.learningEvents = learningEvents

        saveGrades()
        saveOralEntries()
        saveTimetable()
        saveExams()
        saveAbiExams()
        saveLearningEvents()

        let examDates = Dictionary(uniqueKeysWithValues: exams.map { ($0.subject.id.uuidString, $0.date.timeIntervalSince1970) })
        defaults.set(examDates, forKey: "examDates")
        defaults.set(true, forKey: "hasOnboarded")
        defaults.set(true, forKey: "abiturModeEnabled")
        defaults.set(true, forKey: "abiDoubleWeightLKs")
        defaults.set(50.0, forKey: "gradeWrittenWeightPercent")

        if let widgetData = try? JSONEncoder().encode(Set(HomeWidgetType.allCases.map(\.rawValue))) {
            defaults.set(widgetData, forKey: "homeWidgets")
        }

        NotificationCenter.default.post(name: Notification.Name("learningEventsDidChange"), object: nil)
    }

    private func mockupTime(hour: Int, minute: Int) -> Date {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = hour
        components.minute = minute
        return Calendar.current.date(from: components) ?? Date()
    }
    
    func resetAllData() {
        grades = []
        oralEntries = []
        timetable = []
        exams = []
        abiExams = []
        
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: "school_grades")
        defaults.removeObject(forKey: "school_oral")
        defaults.removeObject(forKey: "school_timetable")
        defaults.removeObject(forKey: "school_exams")
        defaults.removeObject(forKey: "school_abiexams")
    }

    
    func addExam(_ exam: Exam) {
        exams.append(exam)
        saveExams()
    }
    
    // MARK: - Grades Logic
    
    func addGrade(_ grade: GradeEntry) {
        grades.append(grade)
        saveGrades()
    }
    
    func addOralEntry(_ entry: OralEntry) {
        oralEntries.append(entry)
        saveOralEntries()
    }
    
    func addTimetableEntry(_ entry: TimetableEntry) {
        timetable.append(entry)
        saveTimetable()
    }

    private var writtenWeightPercent: Double {
        let stored = UserDefaults.standard.object(forKey: "gradeWrittenWeightPercent") as? Double
        return min(100, max(0, stored ?? 50))
    }

    private func weightedAverage(for entries: [GradeEntry]) -> Double? {
        guard !entries.isEmpty else { return nil }

        if let finalGrade = entries
            .filter({ $0.type == .other })
            .sorted(by: { $0.date > $1.date })
            .first {
            return finalGrade.grade.numericValue
        }

        let written = entries.filter { $0.type != .oral && $0.type != .other }
        let oral = entries.filter { $0.type == .oral }

        func simpleAverage(_ values: [GradeEntry]) -> Double? {
            guard !values.isEmpty else { return nil }
            let totalWeight = values.reduce(0.0) { $0 + max(0.0001, $1.weight) }
            guard totalWeight > 0 else { return nil }
            return values.reduce(0.0) { $0 + ($1.grade.numericValue * max(0.0001, $1.weight)) } / totalWeight
        }

        let writtenAverage = simpleAverage(written)
        let oralAverage = simpleAverage(oral)

        switch (writtenAverage, oralAverage) {
        case let (written?, oral?):
            let writtenFactor = writtenWeightPercent / 100.0
            return written * writtenFactor + oral * (1.0 - writtenFactor)
        case let (written?, nil):
            return written
        case let (nil, oral?):
            return oral
        default:
            return nil
        }
    }
    
    func averageGrade(for term: Term) -> Double? {
        let termGrades = grades.filter { $0.term == term }
        guard !termGrades.isEmpty else { return nil }

        var weightedTotal = 0.0
        var totalWeight = 0.0

        for subject in userSubjects {
            guard let subjectAverage = averageForSubject(subject.id, term: term) else { continue }
            let multiplier = Double(block1Multiplier(for: subject))
            weightedTotal += subjectAverage * multiplier
            totalWeight += multiplier
        }

        guard totalWeight > 0 else { return nil }
        return weightedTotal / totalWeight
    }
    
    func averageForSubject(_ subjectId: UUID, term: Term) -> Double? {
        let subjectGrades = grades.filter { $0.subjectId == subjectId && $0.term == term }
        return weightedAverage(for: subjectGrades)
    }
    
    func effectiveAverageStateForSubject(_ subjectId: UUID, term: Term) -> (value: Double, isFallback: Bool)? {
        if let avg = averageForSubject(subjectId, term: term) {
            return (avg, false)
        }
        
        // Fallback: Suche in vorherigen Halbjahren
        let termsInOrder: [Term] = [.q1, .q2, .q3, .q4]
        guard let termIndex = termsInOrder.firstIndex(of: term) else { return nil }
        
        for i in stride(from: termIndex - 1, through: 0, by: -1) {
            let previousTerm = termsInOrder[i]
            if let avg = averageForSubject(subjectId, term: previousTerm) {
                return (avg, true)
            }
        }
        return nil
    }
    
    /// Holt den Durchschnitt für ein Fach/Halbjahr. Falls keiner existiert, wird der letzte bekannte Wert aus vorherigen Halbjahren (q1->q4) kopiert.
    func effectiveAverageForSubject(_ subjectId: UUID, term: Term) -> Double? {
        return effectiveAverageStateForSubject(subjectId, term: term)?.value
    }
    
    
    // MARK: - Abitur Calculation

    var abiDoubleWeightLKs: Bool {
        if let stored = UserDefaults.standard.object(forKey: "abiDoubleWeightLKs") as? Bool {
            return stored
        }
        return true
    }

    func block1Multiplier(for subject: Subject) -> Int {
        (subject.isLK ?? false) && abiDoubleWeightLKs ? 2 : 1
    }

    private var block1CourseValues: [(points: Int, multiplier: Int)] {
        var values: [(points: Int, multiplier: Int)] = []
        for subject in userSubjects {
            let multiplier = block1Multiplier(for: subject)
            for term in [Term.q1, Term.q2, Term.q3, Term.q4] {
                let excluded = subject.excludedTerms?.contains(term.rawValue) ?? false
                guard !excluded, let avg = effectiveAverageForSubject(subject.id, term: term) else { continue }
                values.append((points: Int(round(avg)), multiplier: multiplier))
            }
        }
        return values
    }

    var block1RawCourseCount: Int {
        block1CourseValues.count
    }

    var block1WeightedCourseCount: Int {
        block1CourseValues.reduce(0) { $0 + $1.multiplier }
    }

    var block1Points: Int {
        Int(round(block1AveragePoints * 40.0))
    }
    
    var block2Points: Int {
        var usedMultipliers = 0
        var totalFromExams = 0
        
        for exam in abiExams {
            usedMultipliers += exam.multiplier
            let pointsToUse = exam.points == 0 ? 10 : exam.points // Default 10 points per exam 
            totalFromExams += (pointsToUse * exam.multiplier)
        }
        
        let targetTotalMultipliers = 20
        let missingMultipliers = max(0, targetTotalMultipliers - usedMultipliers)
        
        return totalFromExams + (missingMultipliers * 10)
    }
    
    var totalPoints: Int {
        return block1Points + block2Points
    }
    
    var block1AveragePoints: Double {
        let values = block1CourseValues
        guard !values.isEmpty else { return 0 }
        let weightedTotal = values.reduce(0) { $0 + ($1.points * $1.multiplier) }
        let weightedCount = values.reduce(0) { $0 + $1.multiplier }
        guard weightedCount > 0 else { return 0 }
        return Double(weightedTotal) / Double(weightedCount)
    }

    var block2AveragePoints: Double {
        return Double(block2Points) / 20.0 // 5 Fächer x 4-fach ≈ 20 (bzw. entsprechende Faktoren)
    }

    var totalAveragePoints: Double {
        return Double(totalPoints) / 60.0 // 40 Kurse + 20 Prüfungs-Gewichtungen
    }

    var hasAbiCalculationInput: Bool {
        !grades.isEmpty || abiExams.contains { $0.points > 0 }
    }
    
    var abiAverageGrade: String {
        if !hasAbiCalculationInput {
            return "Offen"
        }
        let pts = totalPoints
        let grade = (17.0 / 3.0) - (Double(pts) / 180.0)
        let final = max(1.0, grade)
        return String(format: "%.1f", final)
    }
    
    func getBestSubject(for term: Term) -> (Subject, Double)? {
        guard !userSubjects.isEmpty else { return nil }
        
        var bestSubject: Subject?
        var bestAverage: Double = -1.0 // Höchste Punktzahl ist am besten
        
        for subject in userSubjects {
            if let avg = averageForSubject(subject.id, term: term) {
                if bestSubject == nil || avg > bestAverage {
                    bestAverage = avg
                    bestSubject = subject
                }
            }
        }
        
        if let best = bestSubject {
            return (best, bestAverage)
        }
        return nil
    }
    
    func getWorstSubject(for term: Term) -> (Subject, Double)? {
        guard !userSubjects.isEmpty else { return nil }
        
        var worstSubject: Subject?
        var worstAverage: Double = 16.0 // Niedrigste Punktzahl ist am schlechtesten
        
        for subject in userSubjects {
            if let avg = averageForSubject(subject.id, term: term) {
                if worstSubject == nil || avg < worstAverage {
                    worstAverage = avg
                    worstSubject = subject
                }
            }
        }
        
        if let worst = worstSubject {
            return (worst, worstAverage)
        }
        return nil
    }
    
    // MARK: - Abi Logic
    
    func toggleLK(for subjectId: UUID) {
        if let index = userSubjects.firstIndex(where: { $0.id == subjectId }) {
            let current = userSubjects[index].isLK ?? false
            userSubjects[index].isLK = !current
            saveUserSubjects()
        }
    }
    
    func toggleExcludedTerm(for subjectId: UUID, term: String) {
        if let index = userSubjects.firstIndex(where: { $0.id == subjectId }) {
            var excluded = userSubjects[index].excludedTerms ?? []
            if excluded.contains(term) {
                excluded.removeAll(where: { $0 == term })
            } else {
                excluded.append(term)
            }
            userSubjects[index].excludedTerms = excluded
            saveUserSubjects()
        }
    }
    
    func saveAbiExam(_ entry: AbiExamEntry) {
        if let idx = abiExams.firstIndex(where: { $0.subjectId == entry.subjectId }) {
            abiExams[idx] = entry
        } else {
            abiExams.append(entry)
        }
        saveAbiExams()
    }

    // MARK: - Widget Helpers
    
    func recentGrades(limit: Int) -> [GradeEntry] {
        return grades.sorted(by: { $0.date > $1.date }).prefix(limit).map { $0 }
    }
    
    func upcomingLearningEvents(limit: Int) -> [LearningEvent] {
        let now = Date()
        return learningEvents
            .filter { $0.date >= now }
            .sorted(by: { $0.date < $1.date })
            .prefix(limit)
            .map { $0 }
    }
}
