import SwiftUI

struct OralParticipationView: View {
    @AppStorage("selectedTerm") private var selectedTermRaw: String = Term.q1.rawValue
    @ObservedObject var dataManager = SchoolDataManager.shared
    
    @State private var timeFilter: String = "Woche" // Heute, Woche, Monat, Alle
    @State private var selectedSubjectId: UUID? = nil
    @State private var selectedType: OralType? = nil
    
    @State private var showAddEntry = false
    @State private var entryToEdit: OralEntry? = nil
    
    var currentTerm: Term {
        Term(rawValue: selectedTermRaw) ?? .q1
    }
    
    var filteredEntries: [OralEntry] {
        var entries = dataManager.oralEntries.filter { $0.term == currentTerm }
        
        // Subject Filter
        if let subId = selectedSubjectId {
            entries = entries.filter { $0.subjectId == subId }
        }
        
        // Type Filter
        if let type = selectedType {
            entries = entries.filter { $0.type == type }
        }
        
        // Time Filter (Heute = 0 days ago, Woche = last 7 days, Monat = last 30 days)
        let now = Date()
        let calendar = Calendar.current
        
        switch timeFilter {
        case "Heute":
            entries = entries.filter { calendar.isDateInToday($0.date) }
        case "Woche":
            if let aWeekAgo = calendar.date(byAdding: .day, value: -7, to: now) {
                entries = entries.filter { $0.date >= aWeekAgo }
            }
        case "Monat":
            if let aMonthAgo = calendar.date(byAdding: .day, value: -30, to: now) {
                entries = entries.filter { $0.date >= aMonthAgo }
            }
        default: break // "Alle"
        }
        
        return entries.sorted { $0.date > $1.date }
    }
    
    var body: some View {
        ZStack {
            DesignTokens.backgroundGradient.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: DesignTokens.spacingLarge) {
                    
                    // Filter Chips Section
                    VStack(alignment: .leading, spacing: 12) {
                        SegmentedTabs(tabs: ["Heute", "Woche", "Monat", "Alle"], selection: $timeFilter)
                            .padding(.horizontal, 18)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                
                                // Subject Filter Picker
                                Menu {
                                    Button("Alle Fächer") { selectedSubjectId = nil }
                                    Divider()
                                    ForEach(dataManager.userSubjects) { subject in
                                        Button(subject.name) { selectedSubjectId = subject.id }
                                    }
                                } label: {
                                    FilterChipLabel(
                                        title: selectedSubjectId == nil ? "Alle Fächer" : dataManager.userSubjects.first(where: { $0.id == selectedSubjectId })?.name ?? "Alle",
                                        icon: "square.grid.2x2",
                                        isActive: selectedSubjectId != nil
                                    )
                                }
                                
                                // Type Filter Picker
                                Menu {
                                    Button("Alle Typen") { selectedType = nil }
                                    Divider()
                                    ForEach(OralType.allCases) { type in
                                        Button("\(type.rawValue)") { selectedType = type }
                                    }
                                } label: {
                                    FilterChipLabel(
                                        title: selectedType == nil ? "Alle Typen" : selectedType!.rawValue,
                                        icon: "line.3.horizontal.decrease.circle",
                                        isActive: selectedType != nil
                                    )
                                }
                            }
                            .padding(.horizontal, 18)
                        }
                    }
                    .padding(.top, 18)
                    
                    // Stats Grid
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                        let todayCount = dataManager.oralEntries.filter { $0.term == currentTerm && Calendar.current.isDateInToday($0.date) }.count
                        StatCard(
                            title: "Heute",
                            value: "\(todayCount)",
                            icon: "sun.max",
                            iconColor: DesignTokens.accent
                        )
                        
                        let weekCount = dataManager.oralEntries.filter {
                            let cal = Calendar.current
                            let diff = cal.dateComponents([.day], from: $0.date, to: Date()).day ?? 0
                            return $0.term == currentTerm && diff <= 7 && diff >= 0
                        }.count
                        StatCard(
                            title: "Woche",
                            value: "\(weekCount)",
                            icon: "calendar",
                            iconColor: .teal
                        )
                        
                        let totalCount = dataManager.oralEntries.filter { $0.term == currentTerm }.count
                        StatCard(
                            title: "Einträge",
                            value: "\(totalCount)",
                            icon: "list.bullet.rectangle",
                            iconColor: .indigo
                        )
                        
                        let positiveCount = dataManager.oralEntries.filter { $0.term == currentTerm && ($0.type == .positive || $0.type == .star) }.count
                        let quote = totalCount > 0 ? (Double(positiveCount) / Double(totalCount)) * 100 : 0
                        StatCard(
                            title: "Quote (+)",
                            value: "\(Int(quote))%",
                            icon: "chart.bar.fill",
                            iconColor: DesignTokens.green
                        )
                    }
                    .padding(.horizontal, 18)
                    
                    // Feed
                    if filteredEntries.isEmpty {
                        EmptyStateCard(icon: "speaker.wave.2", message: "Noch keine mündlichen Einträge. Tippe auf + um einen hinzuzufügen.")
                            .padding(.horizontal, 18)
                            .padding(.top, 12)
                    } else {
                        VStack(spacing: 12) {
                            ForEach(filteredEntries) { entry in
                                Button {
                                    entryToEdit = entry
                                } label: {
                                    OralFeedRow(entry: entry, subject: dataManager.userSubjects.first(where: { $0.id == entry.subjectId }))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 18)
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
                        showAddEntry = true
                    }
                }
            }
        }
        .navigationTitle("Mündlich (\(currentTerm.rawValue))")
        .sheet(isPresented: $showAddEntry) {
            AddOralEntryView()
        }
        .sheet(item: $entryToEdit) { entry in
            AddOralEntryView(entryToEdit: entry)
        }
    }
}

private struct FilterChipLabel: View {
    let title: String
    let icon: String
    let isActive: Bool
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(title)
        }
        .font(.system(size: 13, weight: isActive ? .bold : .medium, design: .rounded))
        .foregroundStyle(isActive ? DesignTokens.accent : .black.opacity(0.6))
        .padding(.vertical, 8)
        .padding(.horizontal, 14)
        .background(
            Capsule()
                .fill(isActive ? DesignTokens.accent.opacity(0.15) : .white.opacity(0.8))
        )
        .overlay(
            Capsule()
                .stroke(isActive ? DesignTokens.accent.opacity(0.3) : .black.opacity(0.05), lineWidth: 1)
        )
    }
}

private struct OralFeedRow: View {
    let entry: OralEntry
    let subject: Subject?
    
    var body: some View {
        HStack(spacing: 14) {
            
            // Icon / Type indicator
            ZStack {
                Circle()
                    .fill(entry.type.color.opacity(0.15))
                    .frame(width: 44, height: 44)
                
                Text(entry.type.rawValue)
                    .font(.system(size: 20))
            }
            
            VStack(alignment: .leading, spacing: 4) {
                // Time & Subject
                HStack(spacing: 6) {
                    Text(entry.date.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.9))
                    
                    Text("•")
                        .foregroundStyle(.black.opacity(0.3))
                    
                    Text(subject?.name ?? "Unbekannt")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(subject?.color.color ?? .black.opacity(0.6))
                }
                
                if let comment = entry.comment, !comment.isEmpty {
                    Text(comment)
                        .font(.system(size: 14, weight: .regular, design: .rounded))
                        .foregroundStyle(.black.opacity(0.6))
                        .lineLimit(2)
                }
            }
            
            Spacer()
            
            VStack {
                Text(entry.date.formatted(.dateTime.day().month()))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.4))
                Spacer()
            }
        }
        .padding(16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
    }
}
