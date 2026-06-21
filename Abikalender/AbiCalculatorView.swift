import SwiftUI

struct AbiCalculatorView: View {
    @ObservedObject var dataManager = SchoolDataManager.shared
    @AppStorage("abiDoubleWeightLKs") private var abiDoubleWeightLKs: Bool = true
    @State private var selectedExam: AbiExamEntry? = nil
    @State private var showAddExam = false

    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)
    private let terms: [Term] = [.q1, .q2, .q3, .q4]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            heroCard

            AbiSectionLabel("BLOCK 1 · QUALIFIKATION")
            lkWeightToggle
            block1SummaryCard

            AbiBlockCard(
                title: "Leistungskurse",
                pointsLabel: "\(lkBlockPoints) P.",
                content: {
                    let subjects = sortedAbiSubjects(dataManager.userSubjects.filter { $0.isLK == true })
                    if subjects.isEmpty {
                        AbiEmptyRow(text: "Keine Leistungskurse markiert.")
                    } else {
                        ForEach(subjects) { subject in
                            SubjectAbiCompactRow(subject: subject, dataManager: dataManager)
                            if subject.id != subjects.last?.id { Divider().opacity(0.5) }
                        }
                    }
                }
            )

            AbiBlockCard(
                title: "Grundkurse",
                pointsLabel: "\(gkBlockPoints) P.",
                content: {
                    let subjects = sortedAbiSubjects(dataManager.userSubjects.filter { !($0.isLK ?? false) })
                    if subjects.isEmpty {
                        AbiEmptyRow(text: "Keine Grundkurse vorhanden.")
                    } else {
                        ForEach(subjects) { subject in
                            SubjectAbiCompactRow(subject: subject, dataManager: dataManager)
                            if subject.id != subjects.last?.id { Divider().opacity(0.5) }
                        }
                    }
                }
            )

            HStack {
                AbiSectionLabel("BLOCK 2 · PRÜFUNGEN")
                Spacer()
                Button {
                    showAddExam = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(accent)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            AbiBlockCard(
                title: "Abiturprüfungen",
                pointsLabel: "\(dataManager.block2Points) P.",
                content: {
                    if sortedAbiExams.isEmpty {
                        AbiEmptyRow(text: "Trage deine Abiprüfungen ein.")
                    } else {
                        ForEach(sortedAbiExams) { exam in
                            Button {
                                selectedExam = exam
                            } label: {
                                AbiExamCompactRow(exam: exam, dataManager: dataManager)
                            }
                            .buttonStyle(.plain)
                            if exam.id != sortedAbiExams.last?.id { Divider().opacity(0.5) }
                        }
                    }
                }
            )
        }
        .sheet(item: $selectedExam) { exam in
            AddAbiExamView(entryToEdit: exam)
        }
        .sheet(isPresented: $showAddExam) {
            AddAbiExamView()
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ABI-GESAMTPUNKTE")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.74))
                .tracking(0.6)
            Text("\(dataManager.totalPoints) / 900")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .opacity(dataManager.hasAbiCalculationInput ? 1 : 0.72)
            Text(abiSubtitle)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.72))

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(.white.opacity(0.25))
                    Capsule()
                        .fill(.white)
                        .frame(width: geo.size.width * min(1, CGFloat(dataManager.totalPoints) / 900))
                }
            }
            .frame(height: 6)
            .padding(.top, 4)
        }
        .padding(18)
        .background(
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [accent.opacity(0.86), Color(red: 1.00, green: 0.70, blue: 0.28).opacity(0.72)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 112, height: 112)
                    .offset(x: 34, y: -34)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var abiSubtitle: String {
        dataManager.hasAbiCalculationInput
            ? "Schnitt: \(dataManager.abiAverageGrade)"
            : "Trage erst Noten oder Abiprüfungen ein. Dann berechnen wir deinen Gesamtschnitt."
    }

    private var lkWeightToggle: some View {
        Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                abiDoubleWeightLKs.toggle()
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(abiDoubleWeightLKs ? accent.opacity(0.14) : .black.opacity(0.05))
                        .frame(width: 42, height: 42)
                    Image(systemName: abiDoubleWeightLKs ? "multiply.circle.fill" : "circle")
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(abiDoubleWeightLKs ? accent : .black.opacity(0.34))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Leistungskurse doppelt gewichten")
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black.opacity(0.78))
                    Text(abiDoubleWeightLKs ? "Q1 bis Q4 werden bei LKs mit Faktor 2 gewichtet." : "Q1 bis Q4 werden gerade einfach gewichtet.")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.44))
                }

                Spacer()

                Text(abiDoubleWeightLKs ? "AN" : "AUS")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(abiDoubleWeightLKs ? .white : .black.opacity(0.4))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(abiDoubleWeightLKs ? accent : .black.opacity(0.06))
                    .clipShape(Capsule())
            }
            .padding(14)
            .background(.white.opacity(0.9))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.black.opacity(0.06), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var block1SummaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Halbjahresnoten")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.56))
                Spacer()
                Text("\(dataManager.block1RawCourseCount)")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.76))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.06))
                    .clipShape(Capsule())
            }

            if abiDoubleWeightLKs {
                HStack {
                    Text("Halbjahresnoten gewichtet")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.56))
                    Spacer()
                    Text("\(dataManager.block1WeightedCourseCount)")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(accent.opacity(0.11))
                        .clipShape(Capsule())
                }
            }
        }
        .padding(14)
        .background(.white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 0.5)
        )
    }

    private var sortedAbiExams: [AbiExamEntry] {
        dataManager.abiExams.sorted { first, second in
            if first.points != second.points {
                return first.points > second.points
            }
            let firstName = dataManager.userSubjects.first(where: { $0.id == first.subjectId })?.name ?? ""
            let secondName = dataManager.userSubjects.first(where: { $0.id == second.subjectId })?.name ?? ""
            return firstName.localizedCaseInsensitiveCompare(secondName) == .orderedAscending
        }
    }

    private func sortedAbiSubjects(_ subjects: [Subject]) -> [Subject] {
        subjects.sorted { first, second in
            let firstAverage = abiSubjectAverage(first)
            let secondAverage = abiSubjectAverage(second)

            switch (firstAverage, secondAverage) {
            case let (a?, b?):
                if a == b { return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending }
                return a > b
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                return first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
            }
        }
    }

    private func abiSubjectAverage(_ subject: Subject) -> Double? {
        let values = terms.compactMap { term -> Double? in
            let isExcluded = subject.excludedTerms?.contains(term.rawValue) ?? false
            guard !isExcluded else { return nil }
            return dataManager.effectiveAverageForSubject(subject.id, term: term)
        }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private var lkBlockPoints: Int {
        rawBlockPoints(for: dataManager.userSubjects.filter { $0.isLK == true })
    }

    private var gkBlockPoints: Int {
        rawBlockPoints(for: dataManager.userSubjects.filter { !($0.isLK ?? false) })
    }

    private func rawBlockPoints(for subjects: [Subject]) -> Int {
        subjects.reduce(0) { total, subject in
            total + terms.reduce(0) { termTotal, term in
                let isExcluded = subject.excludedTerms?.contains(term.rawValue) ?? false
                guard !isExcluded, let average = dataManager.effectiveAverageForSubject(subject.id, term: term) else { return termTotal }
                return termTotal + Int(round(average))
            }
        }
    }
}

private struct AbiSectionLabel: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(.black.opacity(0.35))
            .tracking(0.7)
    }
}

private struct AbiBlockCard<Content: View>: View {
    let title: String
    let pointsLabel: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.75))
                Spacer()
                Text(pointsLabel)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 1.00, green: 0.48, blue: 0.03))
            }

            content()
        }
        .padding(14)
        .background(.white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 0.5)
        )
    }
}

private struct SubjectAbiCompactRow: View {
    let subject: Subject
    @ObservedObject var dataManager: SchoolDataManager

    private let terms: [Term] = [.q1, .q2, .q3, .q4]

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 10) {
                Circle()
                    .fill(subject.color.color)
                    .frame(width: 8, height: 8)
                Text(subject.name)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.72))
                    .lineLimit(1)
                Spacer()
                Text(multiplierLabel)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(subject.isLK == true ? Color(red: 1.00, green: 0.48, blue: 0.03) : .black.opacity(0.45))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((subject.isLK == true ? Color(red: 1.00, green: 0.48, blue: 0.03) : .black).opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text("\(subjectPoints) P.")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(Color(red: 1.00, green: 0.48, blue: 0.03))
            }

            HStack(spacing: 8) {
                ForEach(terms, id: \.self) { term in
                    let state = dataManager.effectiveAverageStateForSubject(subject.id, term: term)
                    let isExcluded = subject.excludedTerms?.contains(term.rawValue) ?? false
                    Button {
                        dataManager.toggleExcludedTerm(for: subject.id, term: term.rawValue)
                    } label: {
                        AbiTermChip(
                            term: term,
                            points: state?.value,
                            isExcluded: isExcluded,
                            isFallback: state?.isFallback ?? false
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, 3)
    }

    private var subjectPoints: Int {
        terms.reduce(0) { total, term in
            let isExcluded = subject.excludedTerms?.contains(term.rawValue) ?? false
            guard !isExcluded, let points = dataManager.effectiveAverageForSubject(subject.id, term: term) else { return total }
            return total + Int(round(points))
        }
    }

    private var multiplierLabel: String {
        if subject.isLK == true {
            return dataManager.abiDoubleWeightLKs ? "LK ×2" : "LK ×1"
        }
        return "GK ×1"
    }
}

private struct AbiTermChip: View {
    let term: Term
    let points: Double?
    let isExcluded: Bool
    let isFallback: Bool

    var body: some View {
        VStack(spacing: 2) {
            Text(term.rawValue)
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.38))
            Text(valueLabel)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(isExcluded ? .red.opacity(0.72) : color)
                .strikethrough(isExcluded, color: .red)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(isExcluded ? .red.opacity(0.08) : color.opacity(isFallback ? 0.06 : 0.11))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .opacity(isFallback ? 0.58 : 1)
    }

    private var valueLabel: String {
        guard let points else { return "-" }
        return "\(Int(round(points)))"
    }

    private var color: Color {
        guard let points else { return .gray }
        switch Int(round(points)) {
        case 12...15: return Color(red: 0.18, green: 0.74, blue: 0.45)
        case 9...11: return Color(red: 0.38, green: 0.72, blue: 0.30)
        case 5...8: return Color(red: 1.00, green: 0.64, blue: 0.10)
        default: return Color(red: 0.95, green: 0.25, blue: 0.10)
        }
    }
}

private struct AbiExamCompactRow: View {
    let exam: AbiExamEntry
    @ObservedObject var dataManager: SchoolDataManager

    var body: some View {
        let subject = dataManager.userSubjects.first(where: { $0.id == exam.subjectId })
        let shownPoints = exam.points == 0 ? 10 : exam.points

        HStack(spacing: 10) {
            Circle()
                .fill(subject?.color.color ?? .gray)
                .frame(width: 8, height: 8)
            Text(subject?.name ?? "Unbekannt")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.72))
                .lineLimit(1)
            Spacer()
            Text("\(shownPoints) P.")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.62))
            Text("×\(exam.multiplier)")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 1.00, green: 0.48, blue: 0.03))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(red: 1.00, green: 0.48, blue: 0.03).opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text("\(shownPoints * exam.multiplier) P.")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(Color(red: 1.00, green: 0.48, blue: 0.03))
        }
        .padding(.vertical, 8)
    }
}

private struct AbiEmptyRow: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(.black.opacity(0.42))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }
}

// MARK: - Add/Edit View

struct AddAbiExamView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var dataManager = SchoolDataManager.shared

    @State private var selectedSubjectId: UUID?
    @State private var selectedPoints: Int = 10
    @State private var multiplierIndex: Int = 1
    let multipliers = [2, 4, 6, 7]

    var entryToEdit: AbiExamEntry?

    init(entryToEdit: AbiExamEntry? = nil) {
        self.entryToEdit = entryToEdit
        if let entry = entryToEdit {
            _selectedSubjectId = State(initialValue: entry.subjectId)
            _selectedPoints = State(initialValue: entry.points == 0 ? 10 : entry.points)
            let mIndex = multipliers.firstIndex(of: entry.multiplier) ?? 1
            _multiplierIndex = State(initialValue: mIndex)
        } else {
            _selectedSubjectId = State(initialValue: SchoolDataManager.shared.userSubjects.first?.id)
        }
    }

    private let pointColumns = [
        GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.backgroundGradient.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        subjectPicker
                        pointsPicker
                        multiplierPicker

                        Button {
                            save()
                        } label: {
                            Text("Speichern")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(DesignTokens.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .disabled(selectedSubjectId == nil)
                    }
                    .padding(18)
                }
            }
            .navigationTitle("Abi-Prüfung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                        .foregroundStyle(DesignTokens.accent)
                }
            }
        }
    }

    private var subjectPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Fach")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)

            if entryToEdit != nil {
                HStack {
                    Text(dataManager.userSubjects.first(where: { $0.id == selectedSubjectId })?.name ?? "Unbekannt")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                    Spacer()
                    Image(systemName: "lock.fill")
                        .foregroundStyle(.secondary.opacity(0.5))
                }
                .padding(14)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            } else {
                Menu {
                    ForEach(dataManager.userSubjects) { sub in
                        Button(sub.name) { selectedSubjectId = sub.id }
                    }
                } label: {
                    HStack {
                        Text(dataManager.userSubjects.first(where: { $0.id == selectedSubjectId })?.name ?? "Prüfungsfach wählen")
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
        }
    }

    private var pointsPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Punkte")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)

            Text("\(selectedPoints)")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(pointsColor(selectedPoints))
                .frame(maxWidth: .infinity)

            LazyVGrid(columns: pointColumns, spacing: 8) {
                ForEach(1...15, id: \.self) { points in
                    Button {
                        selectedPoints = points
                    } label: {
                        Text("\(points)")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(selectedPoints == points ? .white : pointsColor(points))
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .background(selectedPoints == points ? pointsColor(points) : pointsColor(points).opacity(0.11))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var multiplierPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Wertung")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)

            Picker("Wertung", selection: $multiplierIndex) {
                ForEach(0..<multipliers.count, id: \.self) { index in
                    Text("\(multipliers[index])x").tag(index)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding(16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func save() {
        guard let subjectId = selectedSubjectId else { return }
        dataManager.saveAbiExam(AbiExamEntry(subjectId: subjectId, points: selectedPoints, multiplier: multipliers[multiplierIndex]))
        dismiss()
    }

    private func pointsColor(_ points: Int) -> Color {
        switch points {
        case 12...15: return Color(red: 0.18, green: 0.74, blue: 0.45)
        case 9...11: return Color(red: 0.38, green: 0.72, blue: 0.30)
        case 5...8: return Color(red: 1.00, green: 0.64, blue: 0.10)
        default: return Color(red: 0.95, green: 0.25, blue: 0.10)
        }
    }
}
