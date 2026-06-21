import SwiftUI

struct StatisticsView: View {
    // Theme (reuse Home palette)
    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)
    private let green = Color(red: 0.18, green: 0.74, blue: 0.45)

    @State private var allEvents: [LearningEvent] = []
    @State private var selectedScope: Scope = .today
    
    @State private var statisticsTab: String = "Lernen" // Lernen, Schule
    @AppStorage("selectedTerm") private var selectedTermRaw: String = Term.q1.rawValue
    @ObservedObject var dataManager = SchoolDataManager.shared

    enum Scope: String, CaseIterable, Identifiable {
        case today = "Heute"
        case week = "Woche"
        case month = "Monat"
        case all = "Gesamt"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                background

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 16) {
                        header
                        
                        SegmentedTabs(tabs: ["Lernen", "Schule"], selection: $statisticsTab)

                        if statisticsTab == "Lernen" {
                            scopePicker
                            totalsCard
                            focusTrendCard
                            breakdownCard
                        } else {
                            schoolStatisticsContainer
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Statistiken")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: loadEvents)
        }
        .tint(accent)
        .preferredColorScheme(.light) // Dark Mode hier deaktivieren
    }

    // MARK: - Background

    private var background: some View {
        LinearGradient(
            colors: [
                Color(red: 1.00, green: 0.97, blue: 0.93),
                Color(red: 1.00, green: 0.94, blue: 0.88),
                Color(red: 1.00, green: 0.98, blue: 0.95)
            ],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .overlay(
            RadialGradient(
                colors: [accent.opacity(0.12), .clear],
                center: .topTrailing,
                startRadius: 40, endRadius: 420
            )
            .ignoresSafeArea()
        )
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Zusammenfassung")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(.primary)
            Text(dateHeadline)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var scopePicker: some View {
        Picker("", selection: $selectedScope) {
            ForEach(Scope.allCases) { s in
                Text(s.rawValue).tag(s)
            }
        }
        .pickerStyle(.segmented)
        .tint(accent)
    }

    // MARK: - Cards

    private var totalsCard: some View {
        SoftCard {
            HStack(spacing: 16) {
                totalTile(
                    title: "Gesamt‑Minuten",
                    value: totalMinutesFormatted(filteredEvents),
                    icon: "timer",
                    tint: accent
                )
                Divider().frame(height: 52).opacity(0.2)
                totalTile(
                    title: "Ereignisse",
                    value: "\(filteredEvents.count)",
                    icon: "calendar",
                    tint: green
                )
            }
        }
    }

    private func totalTile(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(tint.opacity(0.18)).frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .foregroundStyle(tint)
                        .font(.system(size: 16, weight: .bold))
                }
                Text(value)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var focusTrendCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Fokus‑Trend")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                    Spacer()
                    Text("Täglicher Schnitt: \(minutesString(dailyAverageMinutes))")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                // Heute vs Diese Woche
                HStack(spacing: 16) {
                    trendTile(
                        title: "Heute",
                        minutes: minutesToday,
                        deltaPercent: percentChangeTodayVsAvg
                    )
                    Divider().frame(height: 42).opacity(0.2)
                    trendTile(
                        title: "Diese Woche",
                        minutes: minutesThisWeek,
                        deltaPercent: percentChangeWeekVsAvg
                    )
                }

                // Einfache gestapelte Balken für die aktuelle Woche (Mo–So)
                WeeklyStackedBars(
                    weekData: weekStackData,
                    colors: [
                        .summary: accent,
                        .practice: green,
                        .study: .blue
                    ]
                )
                .frame(height: 160)
            }
        }
    }

    private func trendTile(title: String, minutes: Int, deltaPercent: Int?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(minutesString(minutes))
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                if let delta = deltaPercent {
                    let isUp = delta >= 0
                    HStack(spacing: 6) {
                        Image(systemName: isUp ? "arrow.up" : "arrow.down")
                        Text("\(abs(delta))%")
                    }
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(isUp ? .green : .pink)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var breakdownCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Aufteilung")
                    .font(.system(size: 16, weight: .heavy, design: .rounded))

                let breakdown = minutesByType(filteredEvents)
                HStack(spacing: 12) {
                    ForEach(LearningType.allCases) { type in
                        let minutes = breakdown[type, default: 0]
                        VStack(spacing: 6) {
                            Text(type.displayName)
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                                .foregroundStyle(color(for: type))
                            Text(minutesString(minutes))
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundStyle(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(.black.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
        }
    }

    // MARK: - School Computations & View
    
    private var schoolStatisticsContainer: some View {
        VStack(spacing: 16) {
            
            // Term Selector
            HStack {
                Text("Halbjahr")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Spacer()
                Picker("Halbjahr", selection: $selectedTermRaw) {
                    ForEach(Term.allCases) { t in
                        Text(t.rawValue).tag(t.rawValue)
                    }
                }
                .pickerStyle(.menu)
                .tint(accent)
            }
            .padding(14)
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            
            let term = Term(rawValue: selectedTermRaw) ?? .q1
            
            // Stats Row 1
            HStack(spacing: 16) {
                totalTile(
                    title: "Notenschnitt",
                    value: String(format: "%.2f", dataManager.averageGrade(for: term) ?? 0.0),
                    icon: "sum",
                    tint: accent
                )
                .padding(14)
                .background(.white.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                
                let oralCount = dataManager.oralEntries.filter { $0.term == term }.count
                let posCount = dataManager.oralEntries.filter { $0.term == term && ($0.type == .positive || $0.type == .star) }.count
                let quote = oralCount > 0 ? Int((Double(posCount) / Double(oralCount)) * 100) : 0
                
                totalTile(
                    title: "Mündl. Quote",
                    value: "\(quote)%",
                    icon: "chart.pie.fill",
                    tint: green
                )
                .padding(14)
                .background(.white.opacity(0.92))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            
            // Mündliche Mitarbeit (Oral Participation setup)
            SoftCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Mündliche Mitarbeit (\(term.rawValue))")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                    
                    let termOrals = dataManager.oralEntries.filter { $0.term == term }
                    if termOrals.isEmpty {
                        Text("Noch keine mündlichen Noten eingetragen.")
                            .font(.system(size: 14, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    } else {
                        let grouped = Dictionary(grouping: termOrals, by: { $0.type })
                        HStack(spacing: 12) {
                            ForEach(OralType.allCases) { type in
                                let count = grouped[type]?.count ?? 0
                                VStack(spacing: 6) {
                                    Text(type.rawValue)
                                        .font(.system(size: 24))
                                    Text("\(count)")
                                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.primary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(type.color.opacity(0.1))
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Computations

    private var filteredEvents: [LearningEvent] {
        let cal = Calendar.current
        switch selectedScope {
        case .today:
            return allEvents.filter { cal.isDateInToday($0.date) }
        case .week:
            return allEvents.filter { cal.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) && cal.isDate($0.date, equalTo: Date(), toGranularity: .year) }
        case .month:
            return allEvents.filter { cal.isDate($0.date, equalTo: Date(), toGranularity: .month) && cal.isDate($0.date, equalTo: Date(), toGranularity: .year) }
        case .all:
            return allEvents
        }
    }

    private func minutesByType(_ events: [LearningEvent]) -> [LearningType: Int] {
        var dict: [LearningType: Int] = [:]
        for e in events {
            dict[e.type, default: 0] += e.durationMinutes
        }
        return dict
    }

    private func totalMinutesFormatted(_ events: [LearningEvent]) -> String {
        let m = events.reduce(0) { $0 + $1.durationMinutes }
        return minutesString(m)
    }

    private func minutesString(_ minutes: Int) -> String {
        if minutes < 60 { return "\(minutes) Min." }
        let h = minutes / 60
        let m = minutes % 60
        return m == 0 ? "\(h) Std" : "\(h) Std \(m) Min."
    }

    private var minutesToday: Int {
        let cal = Calendar.current
        return allEvents.filter { cal.isDateInToday($0.date) }.reduce(0) { $0 + $1.durationMinutes }
    }

    private var minutesThisWeek: Int {
        let cal = Calendar.current
        return allEvents.filter {
            cal.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) &&
            cal.isDate($0.date, equalTo: Date(), toGranularity: .year)
        }
        .reduce(0) { $0 + $1.durationMinutes }
    }

    private var dailyAverageMinutes: Int {
        guard !allEvents.isEmpty else { return 0 }
        let cal = Calendar.current
        let groups = Dictionary(grouping: allEvents) { cal.startOfDay(for: $0.date) }
        let perDayTotals = groups.values.map { $0.reduce(0) { $0 + $1.durationMinutes } }
        let avg = Double(perDayTotals.reduce(0, +)) / Double(max(1, perDayTotals.count))
        return Int(avg.rounded())
    }

    private var percentChangeTodayVsAvg: Int? {
        guard dailyAverageMinutes > 0 else { return nil }
        let diff = Double(minutesToday - dailyAverageMinutes) / Double(dailyAverageMinutes)
        return Int((diff * 100).rounded())
    }

    private var percentChangeWeekVsAvg: Int? {
        let cal = Calendar.current
        let weekEvents = allEvents.filter {
            cal.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) &&
            cal.isDate($0.date, equalTo: Date(), toGranularity: .year)
        }
        guard !weekEvents.isEmpty, dailyAverageMinutes > 0 else { return nil }
        let groups = Dictionary(grouping: weekEvents) { cal.startOfDay(for: $0.date) }
        let weekPerDay = groups.values.map { $0.reduce(0) { $0 + $1.durationMinutes } }
        let weekAvg = Double(weekPerDay.reduce(0, +)) / Double(max(1, weekPerDay.count))
        let diff = (weekAvg - Double(dailyAverageMinutes)) / Double(dailyAverageMinutes)
        return Int((diff * 100).rounded())
    }

    private var weekStackData: [(weekday: String, segments: [(LearningType, Int)])] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let today = Date()
        let startOfDay = cal.startOfDay(for: today)
        let weekday = cal.component(.weekday, from: startOfDay)
        let diff = (weekday - cal.firstWeekday + 7) % 7
        let weekStart = cal.date(byAdding: .day, value: -diff, to: startOfDay) ?? startOfDay

        return (0..<7).map { offset in
            let day = cal.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
            let dayEvents = allEvents.filter { cal.isDate($0.date, inSameDayAs: day) }
            let byType = minutesByType(dayEvents)
            let segments: [(LearningType, Int)] = LearningType.allCases.map { ($0, byType[$0, default: 0]) }
            let w = weekdayShort(day)
            return (weekday: w, segments: segments)
        }
    }

    private func color(for type: LearningType) -> Color {
        switch type {
        case .summary: return accent
        case .practice: return green
        case .study: return .blue
        }
    }

    private func weekdayShort(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "EEEEE"
        return f.string(from: date).uppercased()
    }

    private var dateHeadline: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        return f.string(from: Date())
    }

    // MARK: - Data

    private func loadEvents() {
        if let data = UserDefaults.standard.data(forKey: "learningEvents"),
           let decoded = try? JSONDecoder().decode([LearningEvent].self, from: data) {
            allEvents = decoded
        } else {
            allEvents = []
        }
    }
}

// MARK: - Small Stacked Bars

private struct WeeklyStackedBars: View {
    let weekData: [(weekday: String, segments: [(LearningType, Int)])]
    let colors: [LearningType: Color]

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach(Array(weekData.enumerated()), id: \.offset) { _, day in
                VStack(spacing: 6) {
                    StackedBar(segments: day.segments.map {
                        (colors[$0.0] ?? .gray, CGFloat($0.1))
                    })
                    .frame(width: 22, height: 120)

                    Text(day.weekday)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.top, 6)
    }
}

private struct StackedBar: View {
    let segments: [(color: Color, value: CGFloat)]

    var body: some View {
        let total = max(1, segments.map { $0.value }.reduce(0, +))
        GeometryReader { geo in
            VStack(spacing: 2) {
                ForEach(0..<segments.count, id: \.self) { idx in
                    let fraction = segments[idx].value / total
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(segments[idx].color.opacity(0.9))
                        .frame(height: max(2, geo.size.height * fraction))
                }
            }
            .frame(maxWidth: .infinity, alignment: .bottom)
        }
    }
}

// MARK: - Local SoftCard (to fix missing symbol)

private struct SoftCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(16)
            .background(.white.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.black.opacity(0.05), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.05), radius: 16, x: 0, y: 10)
    }
}
