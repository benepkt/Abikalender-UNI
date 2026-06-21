import SwiftUI

struct SubjectGradeDetailView: View {
    let subject: Subject
    @AppStorage("selectedTerm") private var selectedTermRaw: String = Term.q1.rawValue
    @ObservedObject var dataManager = SchoolDataManager.shared

    @State private var showAddGrade = false
    @State private var gradeToEdit: GradeEntry? = nil

    var currentTerm: Term {
        Term(rawValue: selectedTermRaw) ?? .q1
    }

    var gradesForSubject: [GradeEntry] {
        dataManager.grades
            .filter { $0.subjectId == subject.id && $0.term == currentTerm }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        ZStack {
            DesignTokens.backgroundGradient.ignoresSafeArea()

            ScrollView {
                VStack(spacing: DesignTokens.spacingLarge) {

                    // Top Average Card
                    if let avg = dataManager.averageForSubject(subject.id, term: currentTerm) {
                        averageCard(avg: avg)
                    }

                    // Grades List
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Notenverlauf")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.8))
                            .padding(.horizontal, 18)

                        if gradesForSubject.isEmpty {
                            EmptyStateCard(icon: "doc.text.magnifyingglass", message: "Noch keine Noten für \(subject.name) in \(currentTerm.rawValue) eingetragen.")
                                .padding(.horizontal, 18)
                        } else {
                            VStack(spacing: 10) {
                                ForEach(gradesForSubject) { grade in
                                    Button {
                                        gradeToEdit = grade
                                    } label: {
                                        GradeRow(grade: grade, accent: subject.color.color)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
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
        .navigationTitle(subject.name)
        .sheet(isPresented: $showAddGrade) {
            AddGradeView(preselectedSubject: subject)
        }
        .sheet(item: $gradeToEdit) { grade in
            AddGradeView(entryToEdit: grade)
        }
    }

    @ViewBuilder
    private func averageCard(avg: Double) -> some View {
        let nearestGrade = GermanGrade.allCases.min(by: { abs($0.numericValue - avg) < abs($1.numericValue - avg) }) ?? .p11
        VStack(spacing: 4) {
            Text(String(format: "%.2f", avg))
                .font(.system(size: 52, weight: .heavy, design: .rounded))
                .foregroundStyle(nearestGrade.color)

            Text("Ø in \(currentTerm.rawValue)")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadius, style: .continuous))
        .shadow(color: nearestGrade.color.opacity(0.15), radius: 14, x: 0, y: 8)
        .padding(.horizontal, 18)
        .padding(.top, 18)
    }
}

struct GradeRow: View {
    let grade: GradeEntry
    let accent: Color

    var body: some View {
        HStack(spacing: 14) {
            // Grade badge (Notan-style)
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(grade.grade.color.opacity(0.15))
                    .frame(width: 52, height: 52)

                Text(grade.grade.rawValue)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(grade.grade.color)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(gradeTypeTitle)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.9))

                HStack(spacing: 6) {
                    Text(grade.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.45))

                    Text("•")
                        .foregroundStyle(.black.opacity(0.25))

                    Text(weightLabel(grade.weight))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.45))
                }

                if let n = grade.note, !n.isEmpty {
                    Text(n)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(.black.opacity(0.4))
                        .lineLimit(1)
                }
            }

            Spacer()

            // Emoji icon for type
            Text(gradeTypeIcon(grade.type))
                .font(.system(size: 22))
        }
        .padding(14)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 3)
    }

    func weightLabel(_ w: Double) -> String {
        switch w {
        case 1.0: return "Einfach"
        case 2.0: return "Doppelt"
        case 3.0: return "Dreifach"
        default:  return "\(Int(w * 100))%"
        }
    }

    func gradeTypeIcon(_ type: GradeType) -> String {
        switch type {
        case .exam, .test, .presentation: return "✍️"
        case .oral: return "🗣️"
        case .other: return "✅"
        }
    }

    private var gradeTypeTitle: String {
        if grade.type == .other { return "Endnote" }
        return grade.type == .oral ? "Mündlich" : "Schriftlich"
    }
}
