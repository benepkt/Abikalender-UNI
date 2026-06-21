import SwiftUI

struct GradesOverviewView: View {
    @AppStorage("selectedTerm") private var selectedTermRaw: String = Term.q1.rawValue
    @ObservedObject var dataManager = SchoolDataManager.shared

    @State private var showAddGrade = false

    var currentTerm: Term {
        Term(rawValue: selectedTermRaw) ?? .q1
    }

    var body: some View {
        ZStack {
            DesignTokens.backgroundGradient.ignoresSafeArea()

            ScrollView {
                VStack(spacing: DesignTokens.spacingLarge) {

                    // Stats Grid
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        StatCard(
                            title: "Schnitt (\(currentTerm.rawValue))",
                            value: formatGrade(dataManager.averageGrade(for: currentTerm)),
                            icon: "sum",
                            iconColor: gradeColor(for: dataManager.averageGrade(for: currentTerm))
                        )

                        let best = dataManager.getBestSubject(for: currentTerm)
                        StatCard(
                            title: "Bestes Fach",
                            value: best.map { "\($0.0.name) (\(String(format: "%.1f", $0.1)))" } ?? "Noch offen",
                            icon: "medal",
                            iconColor: DesignTokens.green
                        )

                        let worst = dataManager.getWorstSubject(for: currentTerm)
                        StatCard(
                            title: "Schwächstes",
                            value: worst.map { "\($0.0.name) (\(String(format: "%.1f", $0.1)))" } ?? "Noch offen",
                            icon: "exclamationmark.triangle",
                            iconColor: DesignTokens.red
                        )

                        let count = dataManager.grades.filter { $0.term == currentTerm }.count
                        StatCard(
                            title: "Noten",
                            value: "\(count)",
                            icon: "number",
                            iconColor: .blue
                        )
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)

                    // Subjects List
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Fächer")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.8))
                            .padding(.horizontal, 18)

                        if dataManager.userSubjects.isEmpty {
                            EmptyStateCard(icon: "book.closed", message: "Keine Fächer angelegt. Gehe zu den Einstellungen.")
                                .padding(.horizontal, 18)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(sortedSubjectsByAverage) { subject in
                                    NavigationLink {
                                        SubjectGradeDetailView(subject: subject)
                                    } label: {
                                        SubjectGradeRow(subject: subject, term: currentTerm, dataManager: dataManager)
                                    }

                                    if subject.id != sortedSubjectsByAverage.last?.id {
                                        Divider()
                                            .padding(.leading, 70)
                                    }
                                }
                            }
                            .background(.white.opacity(0.92))
                            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignTokens.cornerRadius, style: .continuous)
                                    .stroke(.white.opacity(0.7), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.04), radius: 14, x: 0, y: 8)
                            .padding(.horizontal, 18)
                        }
                    }

                    Spacer(minLength: 80)
                }
            }

            // FAB
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    FloatingAddButton {
                        showAddGrade = true
                    }
                }
            }
        }
        .navigationTitle("Noten (\(currentTerm.rawValue))")
        .sheet(isPresented: $showAddGrade) {
            AddGradeView()
        }
    }

    private func formatGrade(_ value: Double?) -> String {
        guard let val = value else { return "Noch keine Noten" }
        return String(format: "%.2f", val)
    }

    private func gradeColor(for avg: Double?) -> Color {
        guard let avg else { return .gray }
        let nearest = GermanGrade.allCases.min(by: { abs($0.numericValue - avg) < abs($1.numericValue - avg) }) ?? .p11
        return nearest.color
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
}

struct SubjectGradeRow: View {
    let subject: Subject
    let term: Term
    @ObservedObject var dataManager: SchoolDataManager

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(subject.color.color.opacity(0.15))
                    .frame(width: 44, height: 44)

                Text(String(subject.name.prefix(1)))
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(subject.color.color)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(subject.name)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.9))

                // Grade pills for last 3 grades
                let recentGrades = dataManager.grades
                    .filter { $0.subjectId == subject.id && $0.term == term }
                    .sorted { $0.date > $1.date }
                    .prefix(4)

                if recentGrades.isEmpty {
                    Text("Keine Noten")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.3))
                } else {
                    HStack(spacing: 4) {
                        ForEach(recentGrades) { g in
                            Text(g.grade.rawValue)
                                .font(.system(size: 11, weight: .heavy, design: .rounded))
                                .foregroundStyle(g.grade.color)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(g.grade.color.opacity(0.12))
                                .clipShape(Capsule())
                        }
                        if recentGrades.count == 4 {
                            Text("...")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Spacer()

            if let avg = dataManager.averageForSubject(subject.id, term: term) {
                let nearestGrade = GermanGrade.allCases.min(by: { abs($0.numericValue - avg) < abs($1.numericValue - avg) }) ?? .p11
                Text(String(format: "%.2f", avg))
                    .font(.system(size: 18, weight: .heavy, design: .rounded))
                    .foregroundStyle(nearestGrade.color)
            } else {
                Text("Offen")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.3))
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.black.opacity(0.25))
                .padding(.leading, 4)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
    }
}
