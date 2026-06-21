import SwiftUI

struct ExamListView: View {
    @ObservedObject var dataManager = SchoolDataManager.shared
    @State private var examToEdit: Exam? = nil
    @State private var showAddExam = false
    
    var sortedExams: [Exam] {
        dataManager.exams.sorted { $0.date < $1.date }
    }
    
    var body: some View {
        ZStack {
            DesignTokens.backgroundGradient.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 16) {
                    if sortedExams.isEmpty {
                        EmptyStateCard(icon: "calendar.badge.exclamationmark", message: "Keine Klausuren eingetragen.")
                            .padding(.top, 40)
                    } else {
                        ForEach(sortedExams) { exam in
                            Button {
                                examToEdit = exam
                            } label: {
                                ExamRow(exam: exam)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 16)
                    }
                    
                    Spacer(minLength: 80)
                }
                .padding(.top, 16)
            }
            
            // FAB
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    FloatingAddButton {
                        showAddExam = true
                    }
                }
            }
        }
        .navigationTitle("Alle Klausuren")
        .sheet(isPresented: $showAddExam) {
            AddExamView()
        }
        .sheet(item: $examToEdit) { exam in
            AddExamView(examToEdit: exam)
        }
    }
}

struct ExamRow: View {
    let exam: Exam

    private var daysUntilExam: Int {
        Calendar.current.dateComponents(
            [.day],
            from: Calendar.current.startOfDay(for: Date()),
            to: Calendar.current.startOfDay(for: exam.date)
        ).day ?? 0
    }

    private var isPast: Bool {
        daysUntilExam < 0
    }
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(isPast ? Color.green.opacity(0.14) : exam.subject.color.color.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Image(systemName: isPast ? "checkmark.seal.fill" : "doc.plaintext.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(isPast ? .green : exam.subject.color.color)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(exam.subject.name)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.9))
                
                Text(exam.name)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.6))

                if isPast {
                    Text("Geschafft. Stark gemacht.")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.green)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text(exam.date.formatted(.dateTime.day().month()))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(isPast ? .green : DesignTokens.accent)
                
                let days = daysUntilExam
                
                if days == 0 {
                    Text("Heute")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.red)
                } else if days == 1 {
                    Text("Morgen")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.orange)
                } else if days > 1 {
                    Text("in \(days) T.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                } else {
                    Text("Geschafft")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.green)
                }
            }
        }
        .padding(16)
        .background(isPast ? Color.green.opacity(0.08) : .white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isPast ? Color.green.opacity(0.18) : .clear, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
    }
}
