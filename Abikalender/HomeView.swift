import SwiftUI

// MARK: - HomeView

struct HomeView: View {
    @AppStorage("abiturModeEnabled") private var abiturModeEnabled: Bool = true

    @State private var user: User? = nil
    @State private var searchText: String = ""

    // Navigation state
    @State private var subjectForNotes: Subject? = nil
    @State private var showSettings: Bool = false

    // Streak
    @State private var showStreak: Bool = false

    // Persistente Notizen pro Fach
    @State private var notesBySubjectID: [UUID: [Note]] = [:]

    // Theme
    private let accent     = Color(red: 1.00, green: 0.48, blue: 0.03)
    private let accentSoft = Color(red: 1.00, green: 0.72, blue: 0.20)
    private let green      = Color(red: 0.18, green: 0.74, blue: 0.45)

    // School Data
    @StateObject private var schoolData = SchoolDataManager.shared
    @State private var showAddOralEntry   = false
    @State private var activeSubjectForOral: Subject? = nil
    @State private var showQuickLogMenu   = false
    @State private var showAddGrade       = false
    @State private var showAddOral        = false
    @State private var showAddTimetable   = false
    @State private var showOralOverview   = false

    // Widgets
    @State private var activeWidgets: Set<String> = []
    @State private var isEditingWidgets = false

    // Notification observer
    @State private var notificationObserver: NSObjectProtocol?

    // MARK: - Background

    private var background: LinearGradient {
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

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ZStack {
                background.ignoresSafeArea()

                RadialGradient(
                    colors: [accent.opacity(0.14), .clear],
                    center: .topTrailing,
                    startRadius: 40,
                    endRadius: 380
                )
                .ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {

                        topBar

                        greetingHeader

                        weeklyHeroCard

                        dashboardStatsRow

                        latestOralSection

                        if abiturModeEnabled {
                            upcomingExamSection
                        }

                        quickAccessCard

                        Spacer(minLength: 10)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 30)
                }

                if showQuickLogMenu {
                    quickLogOverlay
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                        .zIndex(20)
                }
            }
            .tint(accent)
            .animation(.spring(response: 0.28, dampingFraction: 0.9), value: showQuickLogMenu)
            .onAppear {
                loadData()
                loadNotes()
                loadWidgets()
                notificationObserver = NotificationCenter.default.addObserver(
                    forName: Notification.Name("learningEventsDidChange"),
                    object: nil,
                    queue: .main
                ) { _ in loadData() }
            }
            .onDisappear {
                if let token = notificationObserver {
                    NotificationCenter.default.removeObserver(token)
                    notificationObserver = nil
                }
            }
            .sheet(isPresented: $showStreak) {
                StreakSheet(
                    current:   currentStreakDays(learningEvents: schoolData.learningEvents),
                    longest:   longestStreakDays(learningEvents: schoolData.learningEvents),
                    weekMarks: weekLearningMarks(learningEvents: schoolData.learningEvents),
                    accent:    accent
                )
                .preferredColorScheme(.light)
                .presentationDetents([.fraction(0.42), .medium])
                .presentationDragIndicator(.visible)
            }
            .navigationDestination(isPresented: $showSettings) {
                ProfileView()
            }
            .navigationDestination(isPresented: $showOralOverview) {
                OralParticipationView()
            }
            .navigationDestination(item: $subjectForNotes) { subject in
                SubjectNotesListView(
                    subject: subject,
                    notes: Binding(
                        get: { notesBySubjectID[subject.id] ?? [] },
                        set: { notesBySubjectID[subject.id] = $0; saveNotes() }
                    )
                )
            }
            .sheet(isPresented: $showAddOralEntry) { AddOralEntryView() }
            .sheet(isPresented: $showAddGrade)     { AddGradeView(preselectedSubject: nil) }
            .sheet(isPresented: $showAddOral)      { AddOralEntryView() }
            .sheet(isPresented: $showAddTimetable) {
                AddTimetableEntryView(preselectedWeekday: nil, preselectedWeekType: nil)
            }
        }
        .preferredColorScheme(.light)
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button { showSettings = true } label: {
                Circle()
                    .fill(accent.opacity(0.14))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Text(initials(from: user?.name ?? "A"))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(accent)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil öffnen")

            Spacer()

            Text(todayLabel)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.black.opacity(0.38))

            Spacer()

            Button { showStreak = true } label: {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.9))
                        .frame(width: 44, height: 44)
                        .shadow(color: .black.opacity(0.05), radius: 14, x: 0, y: 8)
                    Image(systemName: "flame.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(accent)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Streak anzeigen")
        }
    }

    // MARK: - Dashboard

    private var greetingHeader: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Willkommen zurück,")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.black.opacity(0.42))
            Text(displayFirstName)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.82))
        }
    }

    private var weeklyHeroCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("DIESE WOCHE")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white.opacity(0.76))
            Text("Lern-Übersicht")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(.white)

            HStack(spacing: 0) {
                heroMetric(value: "\(currentWeekEvents.count)", label: "Focus-Sessions")
                heroDivider
                heroMetric(value: focusDurationLabel(minutes: currentWeekFocusMinutes), label: "Focus-Zeit")
                heroDivider
                heroMetric(value: "\(currentStreakDays(learningEvents: schoolData.learningEvents))", label: "Streak")
            }
        }
        .padding(20)
        .background(
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [accent.opacity(0.86), accentSoft.opacity(0.78)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Circle()
                    .fill(.white.opacity(0.08))
                    .frame(width: 130, height: 130)
                    .offset(x: 42, y: -48)
                Circle()
                    .fill(.white.opacity(0.06))
                    .frame(width: 78, height: 78)
                    .offset(x: -12, y: 96)
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: accent.opacity(0.18), radius: 18, x: 0, y: 10)
    }

    private func heroMetric(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            Text(label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.74))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var heroDivider: some View {
        Rectangle()
            .fill(.white.opacity(0.24))
            .frame(width: 0.6, height: 42)
            .padding(.horizontal, 12)
    }

    private var dashboardStatsRow: some View {
        HStack(spacing: 10) {
            Button {
                NotificationCenter.default.post(name: Notification.Name("navigate.to.school"), object: nil)
            } label: {
                HomeDashboardStatCard(
                    icon: "star.fill",
                    iconColor: accent,
                    value: dashboardAverageText,
                    label: abiturModeEnabled ? "Gesamtschnitt" : "Schnitt"
                )
            }
            .buttonStyle(.plain)

            Button {
                showOralOverview = true
            } label: {
                HomeDashboardStatCard(
                    icon: "person.2.wave.2.fill",
                    iconColor: green,
                    value: "\(currentWeekOralEntries.count)",
                    label: "Mündl. diese Woche"
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var latestOralSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HomeSectionLabel("LETZTE MÜNDLICHE LEISTUNGEN")

            let entries = recentOralEntries
            if entries.isEmpty {
                HomeEmptyDashboardCard(
                    icon: "person.wave.2",
                    title: "Noch keine mündlichen Einträge",
                    subtitle: "Sobald du Beteiligungen einträgst, erscheinen sie hier."
                )
            } else {
                ForEach(entries) { entry in
                    HomeOralDashboardCard(
                        entry: entry,
                        subject: subject(for: entry.subjectId),
                        accent: accent
                    )
                }
            }
        }
    }

    private var upcomingExamSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            HomeSectionLabel("NÄCHSTE PRÜFUNGEN")

            let exams = upcomingDashboardExams
            if exams.isEmpty {
                HomeEmptyDashboardCard(
                    icon: "calendar.badge.clock",
                    title: "Noch keine Prüfungen geplant",
                    subtitle: "Lege im Profil deine Prüfungsfächer und Termine an."
                )
            } else {
                ForEach(exams) { exam in
                    HomeCompactExamCard(exam: exam)
                }
            }
        }
    }

    private var quickAccessCard: some View {
        Button { showQuickLogMenu = true } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(accent.opacity(0.12))
                        .frame(width: 40, height: 40)
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Schuleintrag erstellen")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.78))
                    Text("Note, mündliche Beteiligung oder Stunde")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black.opacity(0.25))
            }
            .padding(14)
            .background(.white.opacity(0.88))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.black.opacity(0.06), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var quickLogOverlay: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.18)
                .ignoresSafeArea()
                .onTapGesture { showQuickLogMenu = false }

            VStack(spacing: 12) {
                Capsule()
                    .fill(.black.opacity(0.12))
                    .frame(width: 42, height: 5)
                    .padding(.top, 4)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Schnell eintragen")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.86))
                    Text("Was möchtest du gerade festhalten?")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.48))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)

                VStack(spacing: 8) {
                    quickLogOption(
                        icon: "star.fill",
                        iconColor: accent,
                        title: "Note eintragen",
                        subtitle: "Klausur, Test oder andere Leistung"
                    ) {
                        showQuickLogMenu = false
                        showAddGrade = true
                    }

                    quickLogOption(
                        icon: "person.2.wave.2.fill",
                        iconColor: green,
                        title: "Mündliche Beteiligung",
                        subtitle: "Mitarbeit direkt dokumentieren"
                    ) {
                        showQuickLogMenu = false
                        showAddOral = true
                    }

                    quickLogOption(
                        icon: "timer",
                        iconColor: .blue,
                        title: "Focus starten",
                        subtitle: "Direkt in deinen Lernmodus wechseln"
                    ) {
                        showQuickLogMenu = false
                        NotificationCenter.default.post(name: Notification.Name("navigate.to.focus"), object: nil)
                    }
                }

                Button {
                    showQuickLogMenu = false
                } label: {
                    Text("Abbrechen")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.58))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.black.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .padding(.bottom, 10)
            .background(.white.opacity(0.96))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(.white.opacity(0.9), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.16), radius: 24, x: 0, y: -8)
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
    }

    private func quickLogOption(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(iconColor.opacity(0.12))
                        .frame(width: 42, height: 42)
                    Image(systemName: icon)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(iconColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.8))
                    Text(subtitle)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.24))
            }
            .padding(12)
            .background(.black.opacity(0.035))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Focus Widget

    @ViewBuilder
    private var focusShortcutWidget: some View {
        Button {
            NotificationCenter.default.post(name: Notification.Name("navigate.to.focus"), object: nil)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(DesignTokens.accent.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Image(systemName: "timer")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(DesignTokens.accent)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Focus starten")
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.85))
                    Text("Blockiere Ablenkungen, lege einen Timer fest")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.55))
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black.opacity(0.3))
            }
            .padding(16)
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadius, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Focus starten")
    }

    // MARK: - Recent Grades Widget

    @ViewBuilder
    private var recentGradesWidget: some View {
        let recent = schoolData.recentGrades(limit: 5)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "star.fill").foregroundStyle(DesignTokens.accent)
                Text("Letzte Noten")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
            }
            if recent.isEmpty {
                Text("Keine Noten vorhanden.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.55))
            } else {
                ForEach(recent) { entry in
                    HStack {
                        let name = schoolData.userSubjects.first(where: { $0.id == entry.subjectId })?.name ?? "Unbekanntes Fach"
                        Text(name)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                        Spacer()
                        Text(entry.grade.rawValue)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(entry.grade.color)
                    }
                }
            }
        }
        .padding(16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
    }

    // MARK: - Upcoming Events Widget

    @ViewBuilder
    private var upcomingEventsWidget: some View {
        let upcoming = schoolData.upcomingLearningEvents(limit: 5)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "calendar").foregroundStyle(DesignTokens.accent)
                Text("Kommende Ereignisse")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
            }
            if upcoming.isEmpty {
                Text("Keine bevorstehenden Ereignisse.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.55))
            } else {
                ForEach(upcoming) { event in
                    HStack {
                        Text(event.type.displayName)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                        Spacer()
                        Text(event.date, style: .date)
                            .font(.system(size: 14, weight: .regular, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
    }

    // MARK: - Edit Widgets

    @ViewBuilder
    private var editWidgetsSection: some View {
        Button { isEditingWidgets.toggle() } label: {
            HStack {
                Image(systemName: "square.grid.2x2")
                Text(isEditingWidgets ? "Bearbeitung beenden" : "Startseite bearbeiten")
                Spacer()
                Image(systemName: isEditingWidgets ? "checkmark.circle.fill" : "chevron.right")
            }
            .padding()
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadius, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 3)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isEditingWidgets) {
            NavigationStack {
                Form {
                    Section(header: Text("Verfügbare Widgets")) {
                        ForEach(HomeWidgetType.allCases) { widget in
                            Toggle(isOn: Binding(
                                get: { activeWidgets.contains(widget.rawValue) },
                                set: { enabled in
                                    if enabled { activeWidgets.insert(widget.rawValue) }
                                    else       { activeWidgets.remove(widget.rawValue) }
                                    saveWidgets()
                                }
                            )) {
                                Label(widget.rawValue, systemImage: widget.icon)
                            }
                        }
                    }
                }
                .navigationTitle("Widgets konfigurieren")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Fertig") { isEditingWidgets = false }
                    }
                }
            }
        }
    }

    // MARK: - Dynamic School Section

    private var dynamicSchoolSection: some View {
        VStack(spacing: 12) {
            if let activeSub = determineActiveSubject() {
                Button {
                    activeSubjectForOral = activeSub
                    showAddOralEntry = true
                } label: {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(activeSub.color.color.opacity(0.15))
                                .frame(width: 48, height: 48)
                            Image(systemName: "person.wave.2.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(activeSub.color.color)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Gerade in \(activeSub.name)?")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.9))
                            Text("Mündliche Beteiligung loggen")
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundStyle(DesignTokens.accent)
                        }
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 24))
                            .foregroundStyle(DesignTokens.accent)
                    }
                    .padding(16)
                    .background(.white.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: DesignTokens.accent.opacity(0.1), radius: 10, y: 5)
                }
                .buttonStyle(.plain)
            } else {
                Button { showQuickLogMenu = true } label: {
                    HStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(DesignTokens.accent.opacity(0.15))
                                .frame(width: 48, height: 48)
                            Image(systemName: "plus")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(DesignTokens.accent)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Schuleintrag erstellen")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.9))
                            Text("Note, mündlich oder Stunde")
                                .font(.system(size: 14, weight: .medium, design: .rounded))
                                .foregroundStyle(.black.opacity(0.5))
                        }
                        Spacer()
                    }
                    .padding(16)
                    .background(.white.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func determineActiveSubject() -> Subject? {
        let now = Date()
        let cal = Calendar.current
        let todayWeekday = cal.component(.weekday, from: now)
        let todayEntries = schoolData.timetable.filter { $0.weekday == todayWeekday }

        for entry in todayEntries {
            let startC = cal.dateComponents([.hour, .minute], from: entry.startTime)
            let endC   = cal.dateComponents([.hour, .minute], from: entry.endTime)
            let nowC   = cal.dateComponents([.hour, .minute], from: now)

            if let sh = startC.hour, let sm = startC.minute,
               let eh = endC.hour,   let em = endC.minute,
               let nh = nowC.hour,   let nm = nowC.minute {
                let startMins = sh * 60 + sm
                let endMins   = eh * 60 + em
                let nowMins   = nh * 60 + nm
                if nowMins >= startMins && nowMins <= endMins {
                    return schoolData.userSubjects.first(where: { $0.id == entry.subjectId })
                }
            }
        }
        return nil
    }

    // MARK: - All Exams Section

    private var allExamsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Prüfungen")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.85))

            if schoolData.exams.isEmpty {
                HomeSoftCard {
                    HStack(spacing: 12) {
                        Image(systemName: "calendar.badge.exclamationmark")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(accent)
                        Text("Du hast aktuell keine Prüfungen geplant.")
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(.black.opacity(0.6))
                        Spacer()
                    }
                }
            } else {
                VStack(spacing: 12) {
                    ForEach(schoolData.exams.sorted { $0.date < $1.date }) { exam in
                        HomeExamCardView(
                            exam: exam,
                            accent: accent,
                            accentSoft: accentSoft,
                            onChevronTap: { subjectForNotes = exam.subject }
                        )
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Learning Balance Card

    private var learningBalanceCard: some View {
        HomeSoftCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(accent.opacity(0.14))
                            .frame(width: 42, height: 42)
                        Image(systemName: "chart.bar.xaxis")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(accent)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Lern-Balance")
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.85))
                        Text("Deine Woche im Überblick")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.black.opacity(0.5))
                    }
                    Spacer()
                }

                let stats = learningTypeStats(for: currentWeekEvents)

                HStack(spacing: 12) {
                    ForEach(LearningType.allCases) { type in
                        VStack(spacing: 4) {
                            Text(type.displayName)
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(color(for: type))
                            Text("\(Int((stats[type, default: 0]) * 100))%")
                                .font(.system(size: 18, weight: .heavy, design: .rounded))
                                .foregroundStyle(.black.opacity(0.85))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(.black.opacity(0.03))
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }

                if let feedback = learningBalanceFeedback(stats: stats) {
                    Text(feedback)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.55))
                        .padding(.top, 2)
                }
            }
        }
    }

    private func color(for type: LearningType) -> Color {
        switch type {
        case .summary:  return accent
        case .practice: return green
        case .study:    return .blue
        }
    }

    // MARK: - Helpers & Data

    private func initials(from name: String) -> String {
        let parts  = name.split(separator: " ")
        let first  = parts.first?.first.map(String.init) ?? "A"
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        return (first + second).uppercased()
    }

    private var currentWeekEvents: [LearningEvent] {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()
        return schoolData.learningEvents.filter { event in
            guard
                let weekNow   = calendar.dateComponents([.weekOfYear, .yearForWeekOfYear], from: now).weekOfYear,
                let weekEvent = calendar.dateComponents([.weekOfYear, .yearForWeekOfYear], from: event.date).weekOfYear
            else { return false }
            return calendar.isDate(event.date, equalTo: now, toGranularity: .year) && weekEvent == weekNow
        }
    }

    private var todayLabel: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "E, d. MMM"
        return formatter.string(from: Date())
    }

    private var displayFirstName: String {
        let name = (user?.name ?? "AbiKalender").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return "AbiKalender" }
        return String(name.split(separator: " ").first ?? Substring(name))
    }

    private var currentWeekFocusMinutes: Int {
        currentWeekEvents.reduce(0) { $0 + $1.durationMinutes }
    }

    private var currentWeekOralEntries: [OralEntry] {
        let calendar = Calendar(identifier: .gregorian)
        let now = Date()
        return schoolData.oralEntries.filter { entry in
            calendar.isDate(entry.date, equalTo: now, toGranularity: .weekOfYear)
            && calendar.isDate(entry.date, equalTo: now, toGranularity: .yearForWeekOfYear)
        }
    }

    private var recentOralEntries: [OralEntry] {
        Array(schoolData.oralEntries.sorted { $0.date > $1.date }.prefix(2))
    }

    private var upcomingDashboardExams: [Exam] {
        guard abiturModeEnabled else { return [] }
        let now = Calendar.current.startOfDay(for: Date())
        var exams = schoolData.exams

        if let rawDates = UserDefaults.standard.dictionary(forKey: "examDates") as? [String: Double] {
            let abiSubjects = schoolData.abiExams.compactMap { abiEntry in
                schoolData.userSubjects.first(where: { $0.id == abiEntry.subjectId })
            }

            for subject in abiSubjects {
                guard let timestamp = rawDates[subject.id.uuidString] else { continue }
                let date = Date(timeIntervalSince1970: timestamp)
                let alreadyExists = exams.contains { existing in
                    existing.subject.id == subject.id
                    && Calendar.current.isDate(existing.date, inSameDayAs: date)
                }
                if !alreadyExists {
                    exams.append(Exam(name: "Abiturprüfung", subject: subject, date: date))
                }
            }
        }

        let upcoming = exams
            .filter { Calendar.current.startOfDay(for: $0.date) >= now }
            .sorted { $0.date < $1.date }

        let completed = exams
            .filter { Calendar.current.startOfDay(for: $0.date) < now }
            .sorted { $0.date > $1.date }

        return Array(upcoming.prefix(3)) + completed
    }

    private var dashboardAverageText: String {
        if abiturModeEnabled {
            return schoolData.abiAverageGrade
        }
        let values = schoolData.grades.map { $0.grade.numericValue }
        guard !values.isEmpty else { return "Offen" }
        let averagePoints = values.reduce(0, +) / Double(values.count)
        let germanGrade = min(6.0, max(1.0, (17.0 - averagePoints) / 3.0))
        return String(format: "%.1f", germanGrade)
    }

    private func subject(for subjectId: UUID) -> Subject? {
        schoolData.userSubjects.first { $0.id == subjectId } ?? user?.subjects.first { $0.id == subjectId }
    }

    private func focusDurationLabel(minutes: Int) -> String {
        guard minutes > 0 else { return "0m" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        if rest == 0 { return "\(hours)h" }
        return "\(hours)h \(rest)m"
    }

    private func learningTypeStats(for events: [LearningEvent]) -> [LearningType: Double] {
        let total = events.reduce(0) { $0 + $1.durationMinutes }
        guard total > 0 else { return [:] }
        var result: [LearningType: Double] = [:]
        for type in LearningType.allCases {
            let minutes = events.filter { $0.type == type }.reduce(0) { $0 + $1.durationMinutes }
            result[type] = Double(minutes) / Double(total)
        }
        return result
    }

    private func learningBalanceFeedback(stats: [LearningType: Double]) -> String? {
        if (stats[.practice] ?? 0) < 0.2 {
            return "Du hast diese Woche wenig geübt. Plane eine kurze Übungssession ein."
        }
        if (stats[.summary] ?? 0) > 0.5 {
            return "Du machst viele Zusammenfassungen. Versuch mehr Üben oder Lernen."
        }
        return nil
    }

    private func loadData() {
        schoolData.loadData()
        if let data = UserDefaults.standard.data(forKey: "userProfile"),
           let loadedUser = try? JSONDecoder().decode(User.self, from: data) {
            user = loadedUser
        } else {
            user = nil
        }
    }

    private func loadNotes() {
        if let data    = UserDefaults.standard.data(forKey: "subjectNotes"),
           let decoded = try? JSONDecoder().decode([UUID: [Note]].self, from: data) {
            notesBySubjectID = decoded
        }
    }

    private func saveNotes() {
        if let data = try? JSONEncoder().encode(notesBySubjectID) {
            UserDefaults.standard.set(data, forKey: "subjectNotes")
        }
    }

    private func loadWidgets() {
        guard let data = UserDefaults.standard.data(forKey: "homeWidgets") else { return }
        if let saved = try? JSONDecoder().decode(Set<String>.self, from: data) {
            activeWidgets = saved
        }
    }

    private func saveWidgets() {
        if let data = try? JSONEncoder().encode(activeWidgets) {
            UserDefaults.standard.set(data, forKey: "homeWidgets")
        }
    }

    // MARK: - Streak Logic

    private func currentStreakDays(learningEvents: [LearningEvent]) -> Int {
        let cal     = Calendar.current
        let daysSet = Set(learningEvents.map { cal.startOfDay(for: $0.date) })
        var count   = 0
        var day     = cal.startOfDay(for: Date())
        while daysSet.contains(day) {
            count += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = prev
        }
        return count
    }

    private var currentStreakDaysIncludingFocusMarker: Int {
        let cal = Calendar.current
        var daysSet = Set(schoolData.learningEvents.map { cal.startOfDay(for: $0.date) })
        if let markerDay = focusQualifiedDay {
            daysSet.insert(markerDay)
        }

        var count = 0
        var day = cal.startOfDay(for: Date())
        while daysSet.contains(day) {
            count += 1
            guard let previous = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    private var focusQualifiedDay: Date? {
        let timestamp = UserDefaults.standard.double(forKey: "focus.streak.qualifiedDay")
        guard timestamp > 0 else { return nil }
        return Calendar.current.startOfDay(for: Date(timeIntervalSince1970: timestamp))
    }

    private func longestStreakDays(learningEvents: [LearningEvent]) -> Int {
        let cal  = Calendar.current
        let days = Array(Set(learningEvents.map { cal.startOfDay(for: $0.date) })).sorted()
        guard !days.isEmpty else { return 0 }
        var longest = 1, current = 1
        for i in 1..<days.count {
            if let prev = cal.date(byAdding: .day, value: 1, to: days[i-1]),
               cal.isDate(prev, inSameDayAs: days[i]) {
                current += 1
                longest  = max(longest, current)
            } else {
                current = 1
            }
        }
        return longest
    }

    private func weekLearningMarks(learningEvents: [LearningEvent]) -> [(String, Bool)] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let today     = cal.startOfDay(for: Date())
        let weekday   = cal.component(.weekday, from: today)
        let diff      = (weekday - cal.firstWeekday + 7) % 7
        let weekStart = cal.date(byAdding: .day, value: -diff, to: today) ?? today
        let setDays   = Set(learningEvents.map { cal.startOfDay(for: $0.date) })
        let df        = DateFormatter()
        df.locale     = Locale(identifier: "de_DE")
        df.dateFormat = "EEEEE"
        return (0..<7).map { offset in
            let day  = cal.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
            return (df.string(from: day).uppercased(), setDays.contains(day))
        }
    }

    private func weekLearningMarksIncludingFocusMarker() -> [(String, Bool, Bool)] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: Date())
        let weekday = cal.component(.weekday, from: today)
        let diff = (weekday - cal.firstWeekday + 7) % 7
        let weekStart = cal.date(byAdding: .day, value: -diff, to: today) ?? today
        var setDays = Set(schoolData.learningEvents.map { cal.startOfDay(for: $0.date) })
        if let markerDay = focusQualifiedDay {
            setDays.insert(markerDay)
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEEE"
        return (0..<7).map { offset in
            let day = cal.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
            return (formatter.string(from: day).uppercased(), setDays.contains(day), cal.isDate(day, inSameDayAs: today))
        }
    }
}

// MARK: - Home Dashboard Components

struct HomeSectionLabel: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(.black.opacity(0.35))
            .tracking(0.7)
            .padding(.top, 2)
    }
}

struct HomeDashboardStatCard: View {
    let icon: String
    let iconColor: Color
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(iconColor.opacity(0.12))
                    .frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(iconColor)
            }

            Text(value)
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.82))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.black.opacity(0.42))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 0.5)
        )
    }
}

struct HomeEmptyDashboardCard: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(.black.opacity(0.04))
                    .frame(width: 38, height: 38)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.black.opacity(0.38))
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.76))
                Text(subtitle)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(14)
        .background(.white.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 0.5)
        )
    }
}

struct HomeOralDashboardCard: View {
    let entry: OralEntry
    let subject: Subject?
    let accent: Color

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Circle()
                    .fill((subject?.color.color ?? accent).opacity(0.9))
                    .frame(width: 8, height: 8)
                Text(subject?.name ?? "Unbekanntes Fach")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.75))
                    .lineLimit(1)
                Spacer()
                Text(relativeDateLabel(entry.date))
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.38))
            }

            HStack {
                Text(entry.comment?.isEmpty == false ? entry.comment! : "Mündliche Beteiligung")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.45))
                    .lineLimit(1)
                Spacer()
                Text(oralLabel(for: entry.type))
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(entry.type.color)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(entry.type.color.opacity(0.12))
                    .clipShape(Capsule())
            }
        }
        .padding(14)
        .background(.white.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 0.5)
        )
    }

    private func oralLabel(for type: OralType) -> String {
        switch type {
        case .star: return "Sehr gut"
        case .positive: return "Gut"
        case .neutral: return "Neutral"
        case .negative: return "Schwach"
        }
    }

    private func relativeDateLabel(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Heute" }
        if calendar.isDateInYesterday(date) { return "Gestern" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "E, d. MMM"
        return formatter.string(from: date)
    }
}

struct HomeCompactExamCard: View {
    let exam: Exam

    private var isPast: Bool {
        Calendar.current.startOfDay(for: exam.date) < Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill((isPast ? Color.green : exam.subject.color.color).opacity(0.12))
                    .frame(width: 38, height: 38)
                Image(systemName: isPast ? "checkmark.seal.fill" : (exam.subject.iconName ?? "calendar.badge.clock"))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(isPast ? .green : exam.subject.color.color)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(exam.subject.name)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.78))
                    .lineLimit(1)
                Text(isPast ? "Geschafft. Richtig stark." : exam.name)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(isPast ? .green : .black.opacity(0.4))
                    .lineLimit(1)
            }

            Spacer()

            Text(daysLeftLabel(until: exam.date))
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(badgeColor(until: exam.date))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(badgeColor(until: exam.date).opacity(0.1))
                .clipShape(Capsule())
        }
        .padding(13)
        .background(isPast ? Color.green.opacity(0.08) : .white.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(isPast ? Color.green.opacity(0.16) : .black.opacity(0.06), lineWidth: 0.5)
        )
    }

    private func badgeColor(until date: Date) -> Color {
        let days = Calendar.current.dateComponents([.day], from: Date(), to: date).day ?? 0
        if days < 0 { return .green }
        if days <= 7 { return Color(red: 0.82, green: 0.16, blue: 0.12) }
        if days <= 21 { return Color(red: 1.00, green: 0.48, blue: 0.03) }
        return Color(red: 0.18, green: 0.74, blue: 0.45)
    }

    private func daysLeftLabel(until date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: Date(), to: date).day ?? 0
        if days == 0 { return "Heute" }
        if days == 1 { return "1 Tag" }
        if days < 0 { return "Geschafft" }
        return "\(days) Tage"
    }
}

// MARK: - HomeSoftCard
// Renamed to avoid conflict with any other SoftCard in the project

struct HomeSoftCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(16)
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(.white.opacity(0.7), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.05), radius: 18, x: 0, y: 10)
    }
}

// MARK: - HomeExamCardView

struct HomeExamCardView: View {
    let exam: Exam
    let accent: Color
    let accentSoft: Color
    var onChevronTap: () -> Void = {}

    private var isPast: Bool {
        Calendar.current.startOfDay(for: exam.date) < Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        HomeSoftCard {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill((isPast ? Color.green : exam.subject.color.color).opacity(0.16))
                        .frame(width: 52, height: 52)
                    Image(systemName: isPast ? "checkmark.seal.fill" : "calendar.badge.clock")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(isPast ? .green : exam.subject.color.color)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(exam.subject.name)
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.88))
                    Text(exam.name)
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.55))
                    Text(daysLeftLabel(until: exam.date))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(isPast ? .green : .black.opacity(0.45))
                }
                Spacer()
                Button(action: onChevronTap) {
                    ZStack {
                        Circle()
                            .fill(.black.opacity(0.04))
                            .frame(width: 36, height: 36)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.black.opacity(0.35))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Notizen für \(exam.subject.name) öffnen")
            }
        }
    }

    private func daysLeftLabel(until date: Date) -> String {
        let days = Calendar.current.dateComponents([.day], from: Date(), to: date).day ?? 0
        if days == 0  { return "Heute" }
        if days == 1  { return "Noch 1 Tag" }
        if days < 0   { return "Geschafft. Du hast es hinter dir." }
        return "Noch \(days) Tage"
    }
}

// MARK: - SubjectNotesListView

struct SubjectNotesListView: View {
    let subject: Subject
    @Binding var notes: [Note]

    @State private var showEditor      = false
    @State private var editingNoteIndex: Int? = nil
    @State private var creatingType: NoteType? = nil

    var body: some View {
        List {
            if notes.isEmpty {
                ContentUnavailableView(
                    "Keine Notizen",
                    systemImage: "pencil.and.outline",
                    description: Text("Lege mit dem Plus oben rechts eine neue Notiz an.")
                )
            } else {
                ForEach(Array(notes.enumerated()), id: \.element.id) { index, note in
                    Button {
                        editingNoteIndex = index
                        showEditor = true
                    } label: {
                        HStack {
                            Image(systemName: note.type == .handwritten ? "scribble.variable" : "text.alignleft")
                                .foregroundStyle(subject.color.color)
                            VStack(alignment: .leading) {
                                Text(noteTitle(for: note)).font(.headline)
                                Text(noteSubtitle(for: note))
                                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .onDelete { indexSet in notes.remove(atOffsets: indexSet) }
            }
        }
        .navigationTitle("Notizen • \(subject.name)")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        creatingType = .handwritten; editingNoteIndex = nil; showEditor = true
                    } label: { Label("Handschriftlich", systemImage: "scribble.variable") }
                    Button {
                        creatingType = .typed; editingNoteIndex = nil; showEditor = true
                    } label: { Label("Getippt", systemImage: "text.alignleft") }
                } label: { Image(systemName: "plus").imageScale(.large) }
            }
        }
        .sheet(isPresented: $showEditor) {
            if let idx = editingNoteIndex, notes.indices.contains(idx) {
                let event = LearningEvent(
                    subject: subject, type: notes[idx].type == .handwritten ? .summary : .study,
                    date: Date(), durationMinutes: 0, curriculumTopics: [], checklist: [], notes: []
                )
                NoteDetailView(event: event, mode: .edit(binding: Binding(
                    get: { notes[idx] }, set: { notes[idx] = $0 }
                )))
            } else if let creatingType {
                let event = LearningEvent(
                    subject: subject, type: creatingType == .handwritten ? .summary : .study,
                    date: Date(), durationMinutes: 0, curriculumTopics: [], checklist: [], notes: []
                )
                NoteDetailView(event: event, mode: .create(initialType: creatingType) { newNote in
                    notes.append(newNote)
                })
            }
        }
    }

    private func noteTitle(for note: Note) -> String {
        note.type == .handwritten ? "Handschriftliche Notiz" : "Getippte Notiz"
    }

    private func noteSubtitle(for note: Note) -> String {
        switch note.content {
        case .typed(let text):
            let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? "Kein Text" : t
        case .handwritten:
            return "PencilKit-Zeichnung"
        }
    }
}

// MARK: - StreakSheet

struct StreakCelebrationOverlay: View {
    let id: UUID
    let streak: Int
    let weekMarks: [(String, Bool, Bool)]
    let accent: Color
    let dismiss: () -> Void

    @State private var animate = false
    @State private var visibleCount = 1
    @State private var particles: [CelebrationParticle] = []

    var body: some View {
        ZStack {
            Color.black.opacity(0.22)
                .ignoresSafeArea()
                .onTapGesture(perform: dismiss)

            VStack(spacing: 0) {
                ZStack {
                    radialShine
                    particlesLayer

                    VStack(spacing: 18) {
                        Capsule()
                            .fill(.black.opacity(0.08))
                            .frame(width: 52, height: 5)
                            .padding(.top, 2)

                        ring

                        VStack(spacing: 5) {
                            Text("\(visibleCount)")
                                .font(.system(size: 54, weight: .black, design: .rounded))
                                .foregroundStyle(.black.opacity(0.82))
                                .contentTransition(.numericText())
                                .scaleEffect(animate ? 1 : 0.45)
                                .opacity(animate ? 1 : 0)
                            Text("Tage Streak")
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundStyle(accent)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(accent.opacity(0.11))
                                .clipShape(Capsule())
                        }

                        VStack(spacing: 6) {
                            Text("Streak weitergeführt!")
                                .font(.system(size: 22, weight: .black, design: .rounded))
                                .foregroundStyle(.black.opacity(0.8))
                            Text("Du hast heute mindestens 10 Minuten fokussiert.")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.42))
                                .multilineTextAlignment(.center)
                        }

                        HStack(spacing: 10) {
                            ForEach(Array(weekMarks.enumerated()), id: \.offset) { _, mark in
                                VStack(spacing: 5) {
                                    Circle()
                                        .fill(mark.1 ? accent : .black.opacity(0.07))
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .stroke(mark.2 ? accent.opacity(0.24) : .clear, lineWidth: 5)
                                        )
                                    Text(mark.0)
                                        .font(.system(size: 10, weight: .bold, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.35))
                                }
                            }
                        }
                        .padding(.top, 2)

                        Button(action: dismiss) {
                            Text("Stark")
                                .font(.system(size: 16, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(
                                    LinearGradient(
                                        colors: [accent, Color(red: 1.00, green: 0.64, blue: 0.16)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 4)
                    }
                    .padding(22)
                }
                .background(
                    .ultraThinMaterial,
                    in: RoundedRectangle(cornerRadius: 32, style: .continuous)
                )
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 1.00, green: 0.97, blue: 0.93).opacity(0.92),
                            Color(red: 1.00, green: 0.91, blue: 0.80).opacity(0.88),
                            Color(red: 1.00, green: 0.98, blue: 0.95).opacity(0.92)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(.white.opacity(0.75), lineWidth: 1)
                )
                .shadow(color: accent.opacity(0.22), radius: 32, x: 0, y: 16)
                .shadow(color: .black.opacity(0.12), radius: 18, x: 0, y: 8)
                .padding(.horizontal, 22)
            }
        }
        .id(id)
        .onAppear(perform: start)
    }

    private var ring: some View {
        ZStack {
            Circle()
                .stroke(accent.opacity(0.10), lineWidth: 14)
                .frame(width: 178, height: 178)
            Circle()
                .stroke(.white.opacity(0.65), lineWidth: 1)
                .frame(width: 196, height: 196)
                .scaleEffect(animate ? 1.04 : 0.82)
                .opacity(animate ? 0 : 1)
                .animation(.easeOut(duration: 1.15).delay(0.35), value: animate)
            Circle()
                .trim(from: 0, to: animate ? 1 : 0)
                .stroke(
                    LinearGradient(
                        colors: [accent, Color(red: 1.00, green: 0.84, blue: 0.16)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    style: StrokeStyle(lineWidth: 14, lineCap: .round)
                )
                .frame(width: 178, height: 178)
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut(duration: 1.15).delay(0.22), value: animate)
            Image(systemName: "flame.fill")
                .font(.system(size: 58, weight: .black))
                .foregroundStyle(
                    LinearGradient(
                        colors: [accent, Color(red: 1.00, green: 0.74, blue: 0.16)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .scaleEffect(animate ? 1 : 0.2)
                .rotationEffect(.degrees(animate ? 2 : -8))
                .animation(.spring(response: 0.42, dampingFraction: 0.58).delay(0.95), value: animate)
                .shadow(color: accent.opacity(0.34), radius: 18, x: 0, y: 8)
        }
        .scaleEffect(animate ? 1 : 0.5)
        .opacity(animate ? 1 : 0)
        .animation(.spring(response: 0.5, dampingFraction: 0.72).delay(0.12), value: animate)
    }

    private var radialShine: some View {
        RadialGradient(
            colors: [Color(red: 1, green: 0.78, blue: 0.32).opacity(0.20), .clear],
            center: .top,
            startRadius: 20,
            endRadius: 230
        )
    }

    private var particlesLayer: some View {
        ZStack {
            ForEach(particles) { particle in
                Circle()
                    .fill(particle.color)
                    .frame(width: particle.size, height: particle.size)
                    .position(particle.start)
                    .offset(y: animate ? -particle.rise : 0)
                    .scaleEffect(animate ? 0.25 : 0.1)
                    .opacity(animate ? 0 : 1)
                    .animation(.easeOut(duration: particle.duration).delay(particle.delay), value: animate)
            }
        }
    }

    private func start() {
        particles = CelebrationParticle.make()
        visibleCount = max(1, streak > 1 ? streak - 4 : 1)
        withAnimation {
            animate = true
        }

        let start = visibleCount
        let target = max(1, streak)
        guard target > start else { return }
        for step in 1...(target - start) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0 + Double(step) * 0.12) {
                visibleCount = start + step
            }
        }
    }
}

struct CelebrationParticle: Identifiable {
    let id = UUID()
    let start: CGPoint
    let size: CGFloat
    let rise: CGFloat
    let delay: Double
    let duration: Double
    let color: Color

    static func make() -> [CelebrationParticle] {
        let colors = [
            Color(red: 1.00, green: 0.48, blue: 0.03),
            Color(red: 1.00, green: 0.70, blue: 0.28),
            Color(red: 1.00, green: 0.42, blue: 0.20),
            Color(red: 1.00, green: 0.84, blue: 0.10)
        ]
        return (0..<28).map { _ in
            CelebrationParticle(
                start: CGPoint(x: CGFloat.random(in: 20...300), y: CGFloat.random(in: 70...360)),
                size: CGFloat.random(in: 4...10),
                rise: CGFloat.random(in: 90...170),
                delay: Double.random(in: 0...0.65),
                duration: Double.random(in: 1.2...1.9),
                color: colors.randomElement() ?? colors[0]
            )
        }
    }
}

struct StreakSheet: View {
    let current:   Int
    let longest:   Int
    let weekMarks: [(String, Bool)]
    let accent:    Color

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Label("Deine Streak", systemImage: "flame.fill")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(accent)
                Spacer()
            }

            HStack(spacing: 14) {
                streakTile(title: "Aktuell", value: "\(current) Tag\(current == 1 ? "" : "e")")
                streakTile(title: "Rekord",  value: "\(longest) Tag\(longest == 1 ? "" : "e")")
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Diese Woche")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    ForEach(Array(weekMarks.enumerated()), id: \.offset) { _, mark in
                        VStack(spacing: 6) {
                            Text(mark.0)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            Circle()
                                .fill(mark.1 ? accent : Color.black.opacity(0.08))
                                .frame(width: 16, height: 16)
                                .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1))
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }

            Spacer(minLength: 8)

            Text("Ein Tag zählt, wenn du mindestens ein Lern‑Event eingetragen hast.")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: [
                    Color(uiColor: .systemGroupedBackground),
                    Color(uiColor: .secondarySystemGroupedBackground)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .preferredColorScheme(.light)
    }

    private func streakTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(accent.opacity(0.18)).frame(width: 36, height: 36)
                    Image(systemName: "flame.fill")
                        .foregroundStyle(accent)
                        .font(.system(size: 16, weight: .bold))
                }
                Text(value)
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 12, x: 0, y: 6)
    }
}

// MARK: - RoundedCornerShape

struct RoundedCornerShape: Shape {
    var radius: CGFloat
    var corners: UIRectCorner

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: radius, height: radius)
        )
        return Path(path.cgPath)
    }
}

// MARK: - Preview

#Preview {
    HomeView()
}
