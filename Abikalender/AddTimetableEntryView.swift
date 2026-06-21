import SwiftUI

struct AddTimetableEntryView: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject var dataManager = SchoolDataManager.shared
    
    @State private var selectedSubjectId: UUID?
    @State private var weekday: Int = 2
    @State private var weekType: String = "Jede Woche" // Jede Woche, A, B
    @State private var startTime: Date = Date()
    @State private var endTime: Date = Date().addingTimeInterval(Self.defaultDuration)
    @State private var room: String = ""
    @State private var isBreak = false
    @State private var userEditedEndTime = false
    @State private var isUpdatingEndTimeFromStart = false
    
    var entryToEdit: TimetableEntry?

    private static let defaultDuration: TimeInterval = 90 * 60
    private static let lastWeekdayKey = "lastTimetableEntryWeekday"
    private static let lastWeekTypeKey = "lastTimetableEntryWeekType"
    private static let lastEndTimeKey = "lastTimetableEntryEndTime"
    
    init(preselectedWeekday: Int? = nil, preselectedWeekType: WeekType? = nil, entryToEdit: TimetableEntry? = nil) {
        self.entryToEdit = entryToEdit
        
        if let entry = entryToEdit {
            _selectedSubjectId = State(initialValue: entry.subjectId)
            _weekday = State(initialValue: entry.weekday)
            _weekType = State(initialValue: entry.weekType?.rawValue ?? "Jede Woche")
            _startTime = State(initialValue: entry.startTime)
            _endTime = State(initialValue: entry.endTime)
            _room = State(initialValue: entry.room ?? "")
            _isBreak = State(initialValue: entry.isBreak == true)
        } else {
            let initialWeekday = Self.initialWeekday(preselectedWeekday)
            let initialWeekType = Self.initialWeekType(preselectedWeekType)
            let initialStart = Self.initialStartTime(weekday: initialWeekday, weekTypeRaw: initialWeekType, hasPinnedWeekday: preselectedWeekday != nil)

            _weekday = State(initialValue: initialWeekday)
            _weekType = State(initialValue: initialWeekType)
            _startTime = State(initialValue: initialStart)
            _endTime = State(initialValue: initialStart.addingTimeInterval(Self.defaultDuration))

            if _selectedSubjectId.wrappedValue == nil {
                _selectedSubjectId = State(initialValue: SchoolDataManager.shared.userSubjects.first?.id)
            }
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                DesignTokens.backgroundGradient.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {

                        entryTypePicker
                        
                        if !isBreak {
                            subjectPicker
                        }
                        
                        // Weekday & WeekType
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Wochentag")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                
                                Picker("Wochentag", selection: $weekday) {
                                    Text("Montag").tag(2)
                                    Text("Dienstag").tag(3)
                                    Text("Mittwoch").tag(4)
                                    Text("Donnerstag").tag(5)
                                    Text("Freitag").tag(6)
                                }
                                .pickerStyle(.menu)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Woche A/B")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                
                                Picker("Woche", selection: $weekType) {
                                    Text("Jede Woche").tag("Jede Woche")
                                    ForEach(WeekType.allCases) { wt in
                                        Text(wt.rawValue).tag(wt.rawValue)
                                    }
                                }
                                .pickerStyle(.menu)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                        }
                        
                        // Times
                        HStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Start")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                
                                DatePicker("", selection: $startTime, displayedComponents: .hourAndMinute)
                                    .datePickerStyle(.compact)
                                    .labelsHidden()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding()
                                    .background(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .onChange(of: startTime) { _, newValue in
                                        guard entryToEdit == nil, !userEditedEndTime else { return }
                                        isUpdatingEndTimeFromStart = true
                                        endTime = newValue.addingTimeInterval(Self.defaultDuration)
                                        DispatchQueue.main.async {
                                            isUpdatingEndTimeFromStart = false
                                        }
                                    }
                            }
                            
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Ende")
                                    .font(.system(size: 14, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                
                                DatePicker("", selection: $endTime, displayedComponents: .hourAndMinute)
                                    .datePickerStyle(.compact)
                                    .labelsHidden()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding()
                                    .background(.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .onChange(of: endTime) { _, _ in
                                        guard !isUpdatingEndTimeFromStart else { return }
                                        userEditedEndTime = true
                                    }
                            }
                        }
                        
                        // Room
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Raum (Optional)")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            
                            TextField("Z.B. A201...", text: $room)
                                .padding()
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        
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
                        .disabled(!canSave)
                        .opacity(canSave ? 1 : 0.55)
                        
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
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                        .foregroundStyle(DesignTokens.accent)
                }
            }
        }
    }

    private var entryTypePicker: some View {
        HStack(spacing: 10) {
            entryTypeButton(title: "Stunde", icon: "book.closed.fill", isSelected: !isBreak) {
                isBreak = false
            }

            entryTypeButton(title: "Pause", icon: "pause.fill", isSelected: isBreak) {
                isBreak = true
            }
        }
        .padding(6)
        .background(.white.opacity(0.8))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func entryTypeButton(title: String, icon: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .heavy))
                Text(title)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
            }
            .foregroundStyle(isSelected ? .white : .black.opacity(0.58))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isSelected ? DesignTokens.accent : .clear)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var subjectPicker: some View {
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
                    Text(dataManager.userSubjects.first(where: { $0.id == selectedSubjectId })?.name ?? "Wähle ein Fach")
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

            if dataManager.userSubjects.isEmpty {
                Text("Du kannst trotzdem eine Pause eintragen. Für Stunden brauchst du zuerst ein Fach.")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
        }
    }
    
    private func saveEntry() {
        guard canSave else { return }
        let parsedWeekType = WeekType(rawValue: weekType)
        let subjectId = selectedSubjectId ?? entryToEdit?.subjectId ?? UUID()
        
        let entry = TimetableEntry(
            id: entryToEdit?.id ?? UUID(),
            subjectId: subjectId,
            weekday: weekday,
            startTime: startTime,
            endTime: endTime,
            weekType: parsedWeekType,
            room: room.isEmpty ? nil : room,
            isBreak: isBreak ? true : nil
        )
        
        if let idx = dataManager.timetable.firstIndex(where: { $0.id == entryToEdit?.id }) {
            dataManager.timetable[idx] = entry
        } else {
            dataManager.timetable.append(entry)
        }
        dataManager.saveTimetable()
        rememberLastCreatedSlot(entry)
        dismiss()
    }
    
    private func deleteEntry() {
        if let idx = dataManager.timetable.firstIndex(where: { $0.id == entryToEdit?.id }) {
            dataManager.timetable.remove(at: idx)
            dataManager.saveTimetable()
        }
        dismiss()
    }

    private static func initialWeekday(_ preselectedWeekday: Int?) -> Int {
        if let preselectedWeekday { return preselectedWeekday }
        let stored = UserDefaults.standard.integer(forKey: lastWeekdayKey)
        return (2...6).contains(stored) ? stored : 2
    }

    private static func initialWeekType(_ preselectedWeekType: WeekType?) -> String {
        if let preselectedWeekType { return preselectedWeekType.rawValue }
        return UserDefaults.standard.string(forKey: lastWeekTypeKey) ?? "Jede Woche"
    }

    private static func initialStartTime(weekday: Int, weekTypeRaw: String, hasPinnedWeekday: Bool) -> Date {
        let defaults = UserDefaults.standard
        let lastWeekday = defaults.integer(forKey: lastWeekdayKey)
        let lastWeekType = defaults.string(forKey: lastWeekTypeKey) ?? "Jede Woche"
        let lastEndTimestamp = defaults.double(forKey: lastEndTimeKey)

        if lastEndTimestamp > 0,
           (!hasPinnedWeekday || lastWeekday == weekday),
           lastWeekType == weekTypeRaw {
            return Date(timeIntervalSince1970: lastEndTimestamp)
        }

        if let latest = latestEndTimeFromExistingEntries(weekday: weekday, weekTypeRaw: weekTypeRaw) {
            return latest
        }

        return timeToday(hour: 8, minute: 0)
    }

    private static func latestEndTimeFromExistingEntries(weekday: Int, weekTypeRaw: String) -> Date? {
        let entries = SchoolDataManager.shared.timetable.filter { entry in
            entry.weekday == weekday && (entry.weekType?.rawValue ?? "Jede Woche") == weekTypeRaw
        }
        return entries.max { lhs, rhs in
            minutesSinceMidnight(lhs.endTime) < minutesSinceMidnight(rhs.endTime)
        }?.endTime
    }

    private static func timeToday(hour: Int, minute: Int) -> Date {
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps) ?? Date()
    }

    private static func minutesSinceMidnight(_ date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    private func rememberLastCreatedSlot(_ entry: TimetableEntry) {
        guard entryToEdit == nil else { return }
        let defaults = UserDefaults.standard
        defaults.set(entry.weekday, forKey: Self.lastWeekdayKey)
        defaults.set(entry.weekType?.rawValue ?? "Jede Woche", forKey: Self.lastWeekTypeKey)
        defaults.set(entry.endTime.timeIntervalSince1970, forKey: Self.lastEndTimeKey)
    }

    private var canSave: Bool {
        isBreak || selectedSubjectId != nil
    }

    private var navigationTitle: String {
        if entryToEdit == nil {
            return isBreak ? "Pause eintragen" : "Stunde eintragen"
        }
        return isBreak ? "Pause bearbeiten" : "Stunde bearbeiten"
    }
}
