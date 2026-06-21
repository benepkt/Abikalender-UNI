import SwiftUI

struct AddExamView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var dataManager = SchoolDataManager.shared
    
    @State private var selectedSubjectId: UUID?
    @State private var name: String = ""
    @State private var date: Date = Date()
    
    var examToEdit: Exam?
    
    init(examToEdit: Exam? = nil) {
        self.examToEdit = examToEdit
        
        if let exam = examToEdit {
            _selectedSubjectId = State(initialValue: exam.subject.id)
            _name = State(initialValue: exam.name)
            _date = State(initialValue: exam.date)
        } else {
            _selectedSubjectId = State(initialValue: SchoolDataManager.shared.userSubjects.first?.id)
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.backgroundGradient.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        
                        // Subject Picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Fach")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)
                            
                            Menu {
                                ForEach(dataManager.userSubjects) { subject in
                                    Button(subject.name) {
                                        selectedSubjectId = subject.id
                                    }
                                }
                            } label: {
                                HStack {
                                    Text(dataManager.userSubjects.first(where: { $0.id == selectedSubjectId })?.name ?? "Wähle...")
                                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.9))
                                    Spacer()
                                    Image(systemName: "chevron.up.chevron.down")
                                        .foregroundStyle(.secondary)
                                }
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                        }
                        
                        // Exam Name
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Name / Thema")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)
                            
                            TextField("Z.B. Analysis 1", text: $name)
                                .font(.system(size: 18, weight: .semibold, design: .rounded))
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        
                        // Date Picker
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Datum")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)
                            
                            DatePicker("Datum wählen", selection: $date, displayedComponents: .date)
                                .datePickerStyle(.graphical)
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .tint(DesignTokens.accent)
                        }
                        
                        // Save Button
                        Button {
                            saveExam()
                        } label: {
                            Text("Speichern")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(DesignTokens.accent)
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                .shadow(color: DesignTokens.accent.opacity(0.3), radius: 8, y: 4)
                        }
                        .padding(.top, 16)
                        
                        if examToEdit != nil {
                            Button {
                                deleteExam()
                            } label: {
                                Text("Klausur löschen")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(.red)
                            }
                            .padding(.top, 8)
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(examToEdit == nil ? "Klausur hinzufügen" : "Klausur bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                        .foregroundStyle(DesignTokens.accent)
                }
            }
        }
    }
    
    private func saveExam() {
        guard let subId = selectedSubjectId,
              let subject = dataManager.userSubjects.first(where: { $0.id == subId }),
              !name.isEmpty else { return }
        
        let exam = Exam(
            id: examToEdit?.id ?? UUID(),
            name: name,
            subject: subject,
            date: date
        )
        
        if let idx = dataManager.exams.firstIndex(where: { $0.id == examToEdit?.id }) {
            dataManager.exams[idx] = exam
            dataManager.saveExams()
        } else {
            dataManager.addExam(exam)
        }
        
        dismiss()
    }
    
    private func deleteExam() {
        if let idx = dataManager.exams.firstIndex(where: { $0.id == examToEdit?.id }) {
            dataManager.exams.remove(at: idx)
            dataManager.saveExams()
        }
        dismiss()
    }
}
