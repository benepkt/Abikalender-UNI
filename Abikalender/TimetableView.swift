import SwiftUI

struct TimetableView: View {
    @ObservedObject var dataManager = SchoolDataManager.shared
    
    @State private var weekType: String = WeekType.a.rawValue
    
    @State private var showAddEntry = false
    @State private var entryToEdit: TimetableEntry? = nil
    
    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)
    
    var gridEntries: [TimetableEntry] {
        let wt = WeekType(rawValue: weekType) ?? .a
        return dataManager.timetable.filter { entry in
            entry.weekType == wt || entry.weekType == nil
        }
    }
    
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 1.00, green: 0.98, blue: 0.95),
                    Color(red: 0.97, green: 0.98, blue: 1.00),
                    Color(red: 1.00, green: 0.95, blue: 0.89)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 12) {
                header
                
                VStack(alignment: .center, spacing: 12) {
                    SegmentedTabs(
                        tabs: WeekType.allCases.map { $0.rawValue },
                        selection: $weekType
                    )
                    .frame(width: 200)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 4)
                
                if gridEntries.isEmpty && dataManager.userSubjects.isEmpty {
                    emptySubjectsState
                } else if gridEntries.isEmpty {
                    emptyTimetableState
                } else {
                    TimetableGridView(
                        entries: gridEntries,
                        subjects: dataManager.userSubjects,
                        onEntryTap: { entry in
                            entryToEdit = entry
                        },
                        onDuplicateEntry: { entry in
                            duplicateEntry(entry)
                        }
                    )
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .safeAreaPadding(.top, 12)
            
            VStack {
                Spacer()
                HStack {
                    Spacer()
                    Button {
                        showAddEntry = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundStyle(.white)
                            .frame(width: 58, height: 58)
                            .background(accent)
                            .clipShape(Circle())
                            .shadow(color: accent.opacity(0.35), radius: 18, x: 0, y: 12)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 24)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationBarHidden(true)
        .sheet(isPresented: $showAddEntry) {
            AddTimetableEntryView(preselectedWeekday: nil, preselectedWeekType: WeekType(rawValue: weekType))
        }
        .sheet(item: $entryToEdit) { entry in
            AddTimetableEntryView(entryToEdit: entry)
        }
    }
    
    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Stundenplan")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.92))
                
                Text("Deine Woche auf einen Blick")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.48))
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(gridEntries.count)")
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(accent)
                Text("Einträge")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.38))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.white.opacity(0.78))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .padding(.horizontal, 20)
    }
    
    private var emptySubjectsState: some View {
        EmptyTimetableCard(
            icon: "books.vertical.fill",
            title: "Noch keine Einträge",
            message: "Tippe auf Plus, um eine Pause einzutragen. Für Unterrichtsstunden legst du zuerst ein Fach an.",
            accent: accent
        )
        .padding(.horizontal, 18)
        .padding(.top, 12)
    }
    
    private var emptyTimetableState: some View {
        EmptyTimetableCard(
            icon: "calendar.badge.plus",
            title: "Noch kein Stundenplan",
            message: "Tippe auf Plus, um deine erste Stunde oder Pause für Woche \(weekType) einzutragen.",
            accent: accent
        )
        .padding(.horizontal, 18)
        .padding(.top, 12)
    }

    private func duplicateEntry(_ entry: TimetableEntry) {
        var duplicate = entry
        duplicate.id = UUID()
        let duration = max(15 * 60, entry.endTime.timeIntervalSince(entry.startTime))
        duplicate.startTime = entry.endTime
        duplicate.endTime = entry.endTime.addingTimeInterval(duration)
        dataManager.timetable.append(duplicate)
        dataManager.saveTimetable()
    }
}

private struct EmptyTimetableCard: View {
    let icon: String
    let title: String
    let message: String
    let accent: Color
    
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 66, height: 66)
                .background(accent.opacity(0.12))
                .clipShape(Circle())
            
            Text(title)
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.88))
            
            Text(message)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.black.opacity(0.48))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(22)
        .background(.white.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.045), radius: 18, x: 0, y: 10)
    }
}

struct TimetableGridView: View {
    let entries: [TimetableEntry]
    let subjects: [Subject]
    let onEntryTap: (TimetableEntry) -> Void
    let onDuplicateEntry: (TimetableEntry) -> Void
    
    let startHour = 7
    let endHour = 17
    let hourHeight: CGFloat = 65
    private let bottomPadding: CGFloat = 120
    
    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            HStack(alignment: .top, spacing: 0) {
                // Time axis
                VStack(alignment: .trailing, spacing: 0) {
                    ForEach(startHour...endHour, id: \.self) { hour in
                        Text("\(hour):00")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .frame(height: hourHeight, alignment: .top)
                            .offset(y: -6) // Center text with the line
                    }
                }
                .frame(width: 44)
                .padding(.top, 30) // Offset for header row
                
                // Days Columns
                GeometryReader { geo in
                    let colWidth = geo.size.width / 5
                    
                    ZStack(alignment: .topLeading) {
                        // Background lines
                        VStack(spacing: 0) {
                            ForEach(startHour...endHour, id: \.self) { _ in
                                Divider()
                                    .frame(height: hourHeight, alignment: .top)
                            }
                        }
                        .padding(.top, 30)
                        
                        // Vertical lines for days
                        HStack(spacing: 0) {
                            ForEach(0..<5, id: \.self) { i in
                                Rectangle()
                                    .fill(Color.gray.opacity(0.1))
                                    .frame(width: 1)
                                    .frame(maxHeight: .infinity)
                                    .offset(x: CGFloat(i) * colWidth)
                            }
                        }
                        .padding(.top, 30)
                        
                        // Header row for days
                        HStack(spacing: 0) {
                            let days = ["Mo", "Di", "Mi", "Do", "Fr"]
                            ForEach(0..<5, id: \.self) { i in
                                Text(days[i])
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .frame(width: colWidth, alignment: .center)
                            }
                        }
                        .frame(height: 30)
                        
                        // Blocks
                        ForEach(entries) { entry in
                            if entry.weekday >= 2 && entry.weekday <= 6 {
                                let colIndex = entry.weekday - 2
                                let frame = frameForEntry(entry)
                                
                                let subject = subjects.first(where: { $0.id == entry.subjectId })
                                
                                Button {
                                    onEntryTap(entry)
                                } label: {
                                    TimetableBlock(entry: entry, subject: subject, width: colWidth - 2, height: frame.height - 2)
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button {
                                        onEntryTap(entry)
                                    } label: {
                                        Label("Bearbeiten", systemImage: "pencil")
                                    }

                                    Button {
                                        onDuplicateEntry(entry)
                                    } label: {
                                        Label("Duplizieren", systemImage: "plus.square.on.square")
                                    }
                                }
                                .offset(x: CGFloat(colIndex) * colWidth + 1, y: frame.y + 1)
                            }
                        }
                    }
                }
                .frame(height: CGFloat(endHour - startHour + 1) * hourHeight + 30)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, bottomPadding)
        }
    }
    
    private func frameForEntry(_ entry: TimetableEntry) -> (y: CGFloat, height: CGFloat) {
        let gridStart = startHour * 60
        let gridEnd = (endHour + 1) * 60
        let startMinutes = min(max(minutesSinceMidnight(entry.startTime), gridStart), gridEnd)
        var endMinutes = min(max(minutesSinceMidnight(entry.endTime), gridStart), gridEnd)
        if endMinutes <= startMinutes {
            endMinutes = min(startMinutes + 15, gridEnd)
        }

        let y = 30 + CGFloat(startMinutes - gridStart) / 60.0 * hourHeight
        let height = max(18, CGFloat(endMinutes - startMinutes) / 60.0 * hourHeight)
        return (y, height)
    }

    private func minutesSinceMidnight(_ date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }
}

struct TimetableBlock: View {
    let entry: TimetableEntry
    let subject: Subject?
    let width: CGFloat
    let height: CGFloat
    
    var body: some View {
        if isCompactBreak {
            compactBreakBody
        } else {
            regularBody
        }
    }

    private var regularBody: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(blockColor.opacity(0.85))
            
            VStack(alignment: .trailing, spacing: 2) {
                Text(entry.startTime.formatted(.dateTime.hour().minute()))
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                
                Spacer()
                
                if entry.isBreak == true {
                    Image(systemName: "pause.fill")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundStyle(.white.opacity(0.9))
                }

                Text(blockTitle)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity, alignment: .center)
                
                Spacer()
            }
            .padding(4)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    private var compactBreakBody: some View {
        HStack(spacing: 4) {
            Image(systemName: "pause.fill")
                .font(.system(size: 7, weight: .black))
            Text("Pause")
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(.white)
        .frame(width: width, height: height)
        .background(blockColor.opacity(0.9))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(.white.opacity(0.28), lineWidth: 0.6)
        )
        .clipped()
    }

    private var isCompactBreak: Bool {
        entry.isBreak == true && height < 34
    }

    private var blockColor: Color {
        if entry.isBreak == true {
            return Color(red: 0.40, green: 0.43, blue: 0.48)
        }
        return subject?.color.color ?? .gray
    }

    private var blockTitle: String {
        if entry.isBreak == true {
            return "PAUSE"
        }
        return String(subject?.name.prefix(3).uppercased() ?? "???")
    }

    }
