import SwiftUI

struct AddOralEntryView: View {
    @Environment(\.dismiss) var dismiss
    @AppStorage("selectedTerm") private var selectedTermRaw: String = Term.q1.rawValue
    @ObservedObject var dataManager = SchoolDataManager.shared
    
    @State private var selectedSubjectId: UUID?
    @State private var type: OralType = .positive
    @State private var date: Date = Date()
    @State private var comment: String = ""
    
    var entryToEdit: OralEntry?
    
    init(entryToEdit: OralEntry? = nil) {
        self.entryToEdit = entryToEdit
        
        if let entry = entryToEdit {
            _selectedSubjectId = State(initialValue: entry.subjectId)
            _type = State(initialValue: entry.type)
            _date = State(initialValue: entry.date)
            _comment = State(initialValue: entry.comment ?? "")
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
                        
                        // Type Selection Row
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Bewertung")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            
                            HStack(spacing: 12) {
                                ForEach(OralType.allCases) { t in
                                    Button {
                                        type = t
                                    } label: {
                                        ZStack {
                                            if type == t {
                                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                    .fill(t.color.opacity(0.15))
                                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                    .stroke(t.color, lineWidth: 2)
                                            } else {
                                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                    .fill(.white)
                                            }
                                            
                                            Text(t.rawValue)
                                                .font(.system(size: 32))
                                                .padding(.vertical, 16)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        
                        // Date & Time
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Zeitpunkt")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            
                            DatePicker("", selection: $date)
                                .datePickerStyle(.compact)
                                .labelsHidden()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        
                        // Comment
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Kommentar (Optional)")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            
                            TextField("Thema der Stunde...", text: $comment)
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        
                        // Term (Hidden usually, but can be viewed)
                        HStack {
                            Text("Zugeordnet zu: \(selectedTermRaw)")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 4)
                        
                        // Save Button
                        Button {
                            saveEntry()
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
                        
                        if entryToEdit != nil {
                            Button {
                                deleteEntry()
                            } label: {
                                Text("Eintrag löschen")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(.red)
                            }
                            .padding(.top, 8)
                        }
                    }
                    .padding(18)
                }
            }
            .navigationTitle(entryToEdit == nil ? "Mündliche Note" : "Mündliche Note bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                        .foregroundStyle(DesignTokens.accent)
                }
            }
        }
    }
    
    private func saveEntry() {
        guard let subId = selectedSubjectId else { return }
        let currentTerm = Term(rawValue: selectedTermRaw) ?? .q1
        
        let entry = OralEntry(
            id: entryToEdit?.id ?? UUID(),
            subjectId: subId,
            term: currentTerm,
            date: date,
            type: type,
            comment: comment.isEmpty ? nil : comment
        )
        
        if let idx = dataManager.oralEntries.firstIndex(where: { $0.id == entryToEdit?.id }) {
            dataManager.oralEntries[idx] = entry
            dataManager.saveOralEntries()
        } else {
            dataManager.addOralEntry(entry)
        }
        
        dismiss()
    }
    
    private func deleteEntry() {
        if let idx = dataManager.oralEntries.firstIndex(where: { $0.id == entryToEdit?.id }) {
            dataManager.oralEntries.remove(at: idx)
            dataManager.saveOralEntries()
        }
        dismiss()
    }
}
