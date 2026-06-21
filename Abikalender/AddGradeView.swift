import SwiftUI

struct AddGradeView: View {
    @Environment(\.dismiss) var dismiss
    @AppStorage("selectedTerm") private var selectedTermRaw: String = Term.q1.rawValue
    @AppStorage("gradeWrittenWeightPercent") private var writtenWeightPercent: Double = 50
    @ObservedObject var dataManager = SchoolDataManager.shared

    var preselectedSubject: Subject?

    @State private var selectedSubjectId: UUID?
    @State private var selectedGrade: GermanGrade? = nil
    @State private var weight: Double = 1.0
    @State private var date: Date = Date()
    @State private var type: GradeType = .exam
    @State private var note: String = ""

    var entryToEdit: GradeEntry?

    init(preselectedSubject: Subject? = nil, entryToEdit: GradeEntry? = nil) {
        self.entryToEdit = entryToEdit

        if let entry = entryToEdit {
            _selectedSubjectId = State(initialValue: entry.subjectId)
            _selectedGrade = State(initialValue: entry.grade)
            _weight = State(initialValue: entry.weight)
            _date = State(initialValue: entry.date)
            _type = State(initialValue: entry.type == .oral || entry.type == .other ? entry.type : .exam)
            _note = State(initialValue: entry.note ?? "")
        } else {
            self.preselectedSubject = preselectedSubject
            if let sub = preselectedSubject {
                _selectedSubjectId = State(initialValue: sub.id)
            } else {
                _selectedSubjectId = State(initialValue: SchoolDataManager.shared.userSubjects.first?.id)
            }
        }
    }

    private let gradeColumns = [
        GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())
    ]

    private var selectableGrades: [GermanGrade] {
        GermanGrade.allCases.filter { $0.numericValue >= 1 }
    }

    private var oralWeightPercent: Double {
        100 - writtenWeightPercent
    }

    private var typeOptions: [(type: GradeType, title: String, subtitle: String, icon: String)] {
        [
            (.exam, "Schriftlich", "z.B. Klausur", "doc.text.fill"),
            (.oral, "Mündlich", "Mitarbeit", "person.wave.2.fill"),
            (.other, "Endnote", "setzt Schnitt", "checkmark.seal.fill")
        ]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {

                        // Subject Picker
                        if preselectedSubject == nil && entryToEdit == nil {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("Fach", systemImage: "book.closed")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)

                                Menu {
                                    ForEach(dataManager.userSubjects) { subject in
                                        Button(subject.name) {
                                            selectedSubjectId = subject.id
                                        }
                                    }
                                } label: {
                                    HStack {
                                        if let sub = dataManager.userSubjects.first(where: { $0.id == selectedSubjectId }) {
                                            Circle().fill(sub.color.color).frame(width: 10, height: 10)
                                        }
                                        Text(dataManager.userSubjects.first(where: { $0.id == selectedSubjectId })?.name ?? "Wähle...")
                                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.black.opacity(0.9))
                                        Spacer()
                                        Image(systemName: "chevron.up.chevron.down")
                                            .foregroundStyle(.secondary)
                                            .font(.system(size: 14))
                                    }
                                    .padding(14)
                                    .background(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
                                }
                            }
                        }

                        // Grade Picker (Notan-Style)
                        VStack(alignment: .leading, spacing: 10) {
                            Label("Note", systemImage: "star")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)

                            // Big grade display
                            HStack {
                                Spacer()
                                VStack(spacing: 2) {
                                    Text(selectedGrade.map(gradePointsDisplay) ?? "–")
                                        .font(.system(size: 56, weight: .heavy, design: .rounded))
                                        .foregroundStyle(selectedGrade?.color ?? .black.opacity(0.24))
                                        .contentTransition(.numericText())
                                    Text(selectedGrade.map { "\(gradePointsDisplay($0)) Punkte" } ?? "Wähle eine Note")
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle((selectedGrade?.color ?? .black.opacity(0.35)).opacity(0.8))
                                }
                                Spacer()
                            }
                            .padding(.vertical, 8)

                            LazyVGrid(columns: gradeColumns, spacing: 8) {
                                ForEach(selectableGrades) { g in
                                    let isSelected = selectedGrade == g
                                    Button {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                            selectedGrade = g
                                        }
                                    } label: {
                                        Text(gradePointsDisplay(g))
                                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                                            .foregroundStyle(isSelected ? .white : g.color)
                                            .frame(maxWidth: .infinity)
                                            .frame(height: 44)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .fill(isSelected ? g.color : g.color.opacity(0.12))
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(isSelected ? g.color : Color.clear, lineWidth: 2)
                                            )
                                            .scaleEffect(isSelected ? 1.06 : 1.0)
                                            .shadow(color: isSelected ? g.color.opacity(0.35) : .clear, radius: 6, y: 3)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)
                        .background(.white.opacity(0.92))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .shadow(color: .black.opacity(0.04), radius: 10, y: 4)

                        // Type & Term Row
                        VStack(spacing: 12) {
                            gradeTypeSelector

                            VStack(alignment: .leading, spacing: 6) {
                                Label("Halbjahr", systemImage: "calendar")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                Picker("Halbjahr", selection: $selectedTermRaw) {
                                    ForEach(Term.allCases.filter { $0 != .abi }) { t in
                                        Text(t.rawValue).tag(t.rawValue)
                                    }
                                }
                                .pickerStyle(.menu)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }

                        // Weight Picker (Mündlich / Schriftlich)
                        if type != .other {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("Gewichtung", systemImage: "scalemass")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)

                                HStack {
                                    Text("Mündlich \(Int(oralWeightPercent))%")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.55))
                                    Spacer()
                                    Text("Schriftlich \(Int(writtenWeightPercent))%")
                                        .font(.system(size: 13, weight: .bold, design: .rounded))
                                        .foregroundStyle(DesignTokens.accent)
                                }

                                Slider(value: $writtenWeightPercent, in: 0...100, step: 5)
                                    .tint(DesignTokens.accent)

                                Text("Standard ist 50/50. Die Gewichtung gilt für deine Durchschnittsberechnung.")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.42))
                            }
                            .padding(14)
                            .background(.white.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
                        } else {
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark.seal.fill")
                                    .font(.system(size: 18, weight: .bold))
                                    .foregroundStyle(DesignTokens.accent)
                                Text("Diese Endnote überschreibt den berechneten Fachschnitt für dieses Halbjahr.")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.5))
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer()
                            }
                            .padding(14)
                            .background(DesignTokens.accent.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }

                        // Date
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Datum", systemImage: "calendar.badge.clock")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)

                            DatePicker("", selection: $date, displayedComponents: .date)
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        // Note
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Notiz (Optional)", systemImage: "pencil")
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)

                            TextField("Kurze Bemerkung...", text: $note)
                                .padding(12)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }

                        // Save Button
                        Button {
                            saveGrade()
                        } label: {
                            Text("Speichern")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(DesignTokens.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .shadow(color: DesignTokens.accent.opacity(0.35), radius: 10, y: 5)
                        }
                        .padding(.top, 8)
                        .disabled(selectedGrade == nil)
                        .opacity(selectedGrade == nil ? 0.45 : 1)

                        if entryToEdit != nil {
                            Button {
                                deleteGrade()
                            } label: {
                                Label("Eintrag löschen", systemImage: "trash")
                                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.red)
                            }
                            .padding(.top, 4)
                        }
                    }
                    .padding(18)
                    .padding(.bottom, 20)
                }
            }
            .navigationTitle(entryToEdit == nil ? "Neue Note" : "Note bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                        .foregroundStyle(DesignTokens.accent)
                }
            }
        }
    }

    private func gradeLabel(_ g: GermanGrade) -> String {
        return g.gradeLabel
    }

    private func gradePointsDisplay(_ g: GermanGrade) -> String {
        String(Int(g.numericValue))
    }

    private var gradeTypeSelector: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Art", systemImage: "tag")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                ForEach(typeOptions, id: \.type) { option in
                    let isSelected = type == option.type
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            type = option.type
                        }
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: option.icon)
                                .font(.system(size: 16, weight: .bold))
                            Text(option.title)
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.78)
                            Text(option.subtitle)
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.68)
                                .opacity(0.7)
                        }
                        .foregroundStyle(isSelected ? .white : .black.opacity(0.62))
                        .frame(maxWidth: .infinity)
                        .frame(height: 72)
                        .background(isSelected ? DesignTokens.accent : .white)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(isSelected ? DesignTokens.accent : .black.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
    }

    private func saveGrade() {
        guard let subId = selectedSubjectId, let selectedGrade else { return }
        let term = Term(rawValue: selectedTermRaw) ?? .q1

        let grade = GradeEntry(
            id: entryToEdit?.id ?? UUID(),
            subjectId: subId,
            term: term,
            date: date,
            type: type,
            grade: selectedGrade,
            weight: 1.0,
            note: note.isEmpty ? nil : note
        )

        if let idx = dataManager.grades.firstIndex(where: { $0.id == entryToEdit?.id }) {
            dataManager.grades[idx] = grade
            dataManager.saveGrades()
        } else {
            dataManager.addGrade(grade)
        }

        dismiss()
    }

    private func deleteGrade() {
        if let idx = dataManager.grades.firstIndex(where: { $0.id == entryToEdit?.id }) {
            dataManager.grades.remove(at: idx)
            dataManager.saveGrades()
        }
        dismiss()
    }
}
