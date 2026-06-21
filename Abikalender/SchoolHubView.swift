import SwiftUI

enum SchoolRoute: Hashable {
    case grades
    case oral
    case timetable
    case exams
}

struct SchoolHubView: View {
    @AppStorage("selectedTerm") private var selectedTerm: String = Term.q1.rawValue
    @AppStorage("abiturModeEnabled") private var abiturModeEnabled: Bool = true
    @Binding var path: NavigationPath
    @ObservedObject var dataManager = SchoolDataManager.shared

    @State private var showAddGrade = false
    @State private var gradeSubject: Subject? = nil
    @State private var gradeToEdit: GradeEntry? = nil

    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)
    private var terms: [Term] {
        abiturModeEnabled ? [.q1, .q2, .q3, .q4, .abi] : [.q1, .q2, .q3, .q4]
    }

    private var currentTerm: Term {
        let term = Term(rawValue: selectedTerm) ?? .q1
        if term == .abi && !abiturModeEnabled { return .q1 }
        return term
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                pageBackground.ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        termSelector

                        if currentTerm == .abi && abiturModeEnabled {
                            AbiCalculatorView()
                        } else {
                            currentAverageCard
                            subjectsSection
                        }

                        Spacer(minLength: 86)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 22)
                    .padding(.bottom, 22)
                }

                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button {
                            gradeSubject = nil
                            showAddGrade = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 62, height: 62)
                                .background(accent)
                                .clipShape(Circle())
                                .shadow(color: accent.opacity(0.28), radius: 18, x: 0, y: 10)
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 20)
                        .padding(.bottom, 18)
                    }
                }
            }
            .navigationDestination(for: SchoolRoute.self) { route in
                switch route {
                case .grades:
                    GradesOverviewView()
                case .oral:
                    OralParticipationView()
                case .timetable:
                    TimetableView()
                case .exams:
                    ExamListView()
                }
            }
            .sheet(isPresented: $showAddGrade) {
                AddGradeView(preselectedSubject: gradeSubject)
            }
            .sheet(item: $gradeToEdit) { grade in
                AddGradeView(entryToEdit: grade)
            }
            .navigationBarHidden(true)
            .onAppear {
                if !abiturModeEnabled && selectedTerm == Term.abi.rawValue {
                    selectedTerm = Term.q1.rawValue
                }
            }
            .onChange(of: abiturModeEnabled) { _, enabled in
                if !enabled && selectedTerm == Term.abi.rawValue {
                    selectedTerm = Term.q1.rawValue
                }
            }
        }
    }

    private var pageBackground: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 1.00, green: 0.97, blue: 0.93),
                Color(red: 1.00, green: 0.94, blue: 0.88),
                Color(red: 1.00, green: 0.98, blue: 0.95)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(accent.opacity(0.13))
                    .frame(width: 54, height: 54)
                Image(systemName: "chart.bar.doc.horizontal.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Noten")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.82))
                Text("Deine Leistungen auf einen Blick")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.38))
            }

            Spacer()
        }
    }

    private var termSelector: some View {
        HStack(spacing: 4) {
            ForEach(terms) { term in
                Button {
                    selectedTerm = term.rawValue
                } label: {
                    Text(term.rawValue)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(currentTerm == term ? .black.opacity(0.82) : .black.opacity(0.42))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(currentTerm == term ? .white : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .shadow(color: currentTerm == term ? .black.opacity(0.08) : .clear, radius: 4, y: 1)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(.black.opacity(0.05))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var currentAverageCard: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(averageColor(for: currentTerm).opacity(0.12))
                    .frame(width: 44, height: 44)
                Image(systemName: "star.fill")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(averageColor(for: currentTerm))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(averageLabel(for: currentTerm))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.82))
                    .monospacedDigit()
                Text("Schnitt \(currentTerm.rawValue)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }

            Spacer()
        }
        .padding(16)
        .background(.white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 0.5)
        )
    }

    private var subjectsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("FÄCHER")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.35))
                .tracking(0.7)

            if dataManager.userSubjects.isEmpty {
                emptySubjectsCard
            } else {
                VStack(spacing: 10) {
                    ForEach(sortedSubjectsByAverage) { subject in
                        SubjectGradesOverviewCard(
                            subject: subject,
                            term: currentTerm,
                            grades: grades(for: subject, term: currentTerm),
                            average: dataManager.averageForSubject(subject.id, term: currentTerm),
                            onAddGrade: {
                                gradeSubject = subject
                                showAddGrade = true
                            },
                            onEditGrade: { grade in
                                gradeToEdit = grade
                            }
                        )
                    }
                }
            }
        }
    }

    private var emptySubjectsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "book.closed")
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(accent)
            Text("Noch keine Fächer")
                .font(.system(size: 17, weight: .bold, design: .rounded))
            Text("Lege zuerst Fächer im Profil an, dann kannst du hier Noten eintragen.")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func grades(for subject: Subject, term: Term) -> [GradeEntry] {
        dataManager.grades
            .filter { $0.subjectId == subject.id && $0.term == term }
            .sorted { $0.date < $1.date }
    }

    private var sortedSubjectsByAverage: [Subject] {
        dataManager.userSubjects.sorted { first, second in
            let firstAverage = dataManager.averageForSubject(first.id, term: currentTerm)
            let secondAverage = dataManager.averageForSubject(second.id, term: currentTerm)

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

    private func averageLabel(for term: Term) -> String {
        guard let average = dataManager.averageGrade(for: term) else { return "Noch keine Noten" }
        return String(format: "%.1f", average)
    }

    private func averageColor(for term: Term) -> Color {
        guard let average = dataManager.averageGrade(for: term) else { return .gray }
        let nearest = GermanGrade.allCases.min(by: { abs($0.numericValue - average) < abs($1.numericValue - average) }) ?? .p11
        return nearest.color
    }
}

private struct SubjectGradesOverviewCard: View {
    let subject: Subject
    let term: Term
    let grades: [GradeEntry]
    let average: Double?
    let onAddGrade: () -> Void
    let onEditGrade: (GradeEntry) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Circle()
                    .fill(subject.color.color)
                    .frame(width: 10, height: 10)

                Text(subject.name)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.78))
                    .lineLimit(1)

                Spacer()

                Text(averageLabel)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(averageColor)

                Button(action: onAddGrade) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(subject.color.color)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    if grades.isEmpty {
                        ForEach(0..<3, id: \.self) { _ in
                            Button(action: onAddGrade) {
                                emptyGradePill(label: "frei")
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        ForEach(Array(grades.enumerated()), id: \.element.id) { index, entry in
                            Button {
                                onEditGrade(entry)
                            } label: {
                                gradePill(entry: entry, label: gradeLabel(for: entry, index: index))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(.white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 0.5)
        )
    }

    private var averageLabel: String {
        guard let average else { return "Ø offen" }
        return "Ø \(String(format: "%.1f", average))"
    }

    private var averageColor: Color {
        guard let average else { return .gray }
        let nearest = GermanGrade.allCases.min(by: { abs($0.numericValue - average) < abs($1.numericValue - average) }) ?? .p11
        return nearest.color
    }

    private func gradePill(entry: GradeEntry, label: String) -> some View {
        VStack(spacing: 2) {
            Text(gradeDisplay(entry.grade))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(entry.grade.color)
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.35))
                .lineLimit(1)
        }
        .frame(width: 58)
        .padding(.vertical, 8)
        .background(entry.grade.color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func emptyGradePill(label: String) -> some View {
        VStack(spacing: 2) {
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .bold))
            Text("frei")
                .font(.system(size: 9, weight: .bold, design: .rounded))
        }
        .foregroundStyle(.black.opacity(0.22))
        .frame(width: 58)
        .padding(.vertical, 8)
        .background(.black.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func gradeLabel(for entry: GradeEntry, index: Int) -> String {
        if entry.type == .other { return "Endnote" }
        return entry.type == .oral ? "Mdl." : "Schr."
    }

    private func gradeDisplay(_ grade: GermanGrade) -> String {
        String(Int(grade.numericValue))
    }
}

#Preview {
    SchoolHubView(path: .constant(NavigationPath()))
}
