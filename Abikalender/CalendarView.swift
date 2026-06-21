import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import WidgetKit
import ActivityKit
import UIKit

struct CalendarView: View {

    // Deep-Link: optionales Event, das fokussiert werden soll
    var deepLinkEventID: UUID? = nil
    @Binding var selectedTab: Int // Zur Navigation in andere Tabs
    @Binding var schoolPath: NavigationPath
    @State private var deepLinkHandled: Bool = false

    // MARK: - Data
    @State private var user: User? = nil
    @State private var allEvents: [LearningEvent] = []
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: Date())
    // Neue Anzeige-Wochenbasis für horizontales Swipen
    @State private var displayedWeekStart: Date = Calendar.current.startOfDay(for: Date())

    // MARK: - UI State
    enum Scope: String, CaseIterable, Identifiable {
        case day = "Tag"
        case week = "Woche"
        case month = "Monat"
        var id: String { rawValue }
    }

    @State private var scope: Scope = .day
    @State private var selectedEvent: LearningEvent? = nil

    // Add / Edit
    @State private var isShowingCreateEvent: Bool = false

    // Stundenbereich: 0–23, damit auch Nachtstunden sichtbar sind
    private let hourRange = 0...23

    // Theme
    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                background

                VStack(spacing: 14) {
                    header

                    scopePicker

                    weekStripWithTodayButton

                    content
                }
                .safeAreaPadding(.top, 12)
                .safeAreaPadding(.horizontal, 18)

                floatingAddButton
                    .padding(.trailing, 24)
                    .padding(.bottom, 20)
            }
            .navigationBarHidden(true)
            .onAppear {
                requestNotificationPermission()
                loadUser()
                loadEvents()
                // Basis-Wochenstart an ausgewähltes Datum anpassen
                displayedWeekStart = startOfWeek(for: selectedDate)
                // Live Activity für Event starten, wenn eins in <=10 Minuten beginnt
                startEventLiveActivityIfNeeded()
                // Deep-Link ggf. anwenden
                handleDeepLinkIfNeeded()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                rescheduleAllNotifications()
                WidgetCenter.shared.reloadAllTimelines()
            }
            .onChange(of: selectedDate) { _, newValue in
                // Wenn das ausgewählte Datum geändert wird (z. B. Monatsansicht),
                // den angezeigten Wochenstart synchronisieren.
                displayedWeekStart = startOfWeek(for: newValue)
            }
            .sheet(item: $selectedEvent) { event in
                // Fächerliste für das Sheet – falls leer, Picker vermeiden
                let subjects = user?.subjects ?? []

                EventDetailSheet(
                    event: bindingForEvent(event),
                    subjects: subjects,
                    onDelete: {
                        delete(event: event)
                        selectedEvent = nil
                    }
                )
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $isShowingCreateEvent) {
                CreateEventSheet(
                    subjects: user?.subjects ?? [],
                    selectedDate: selectedDate,
                    accent: accent
                ) { newEvent in
                    allEvents.append(newEvent)
                    saveEvents()
                }
                .presentationDetents([PresentationDetent.fraction(0.52), .large])
                .presentationDragIndicator(.visible)
            }
        }
        .preferredColorScheme(.light) // Dark Mode hier deaktivieren
    }

    // MARK: - Background

    private var background: some View {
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
        .overlay(
            RadialGradient(
                colors: [accent.opacity(0.18), .clear],
                center: .topTrailing,
                startRadius: 30,
                endRadius: 460
            )
            .ignoresSafeArea()
        )
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(monthTitle(for: selectedDate))
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black.opacity(0.92))

                    HStack(spacing: 8) {
                        Image(systemName: "calendar.day.timeline.left")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(accent)
                        Text(dayTitle(for: selectedDate))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.48))
                    }
                }
                .padding(.top, 2)

                Spacer()

                Button {
                    DispatchQueue.main.async {
                        selectedTab = 3
                        schoolPath.append(SchoolRoute.timetable)
                    }
                } label: {
                    Image(systemName: "backpack.fill")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(accent)
                        .frame(width: 42, height: 42)
                        .background(accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Zum Stundenplan"))
            }

            HStack(spacing: 10) {
                CalendarMetricTile(
                    title: "Events",
                    value: "\(eventsForSelectedDate.count)",
                    icon: "bolt.fill",
                    tint: accent
                )
                CalendarMetricTile(
                    title: "Minuten",
                    value: "\(minutesForSelectedDate)",
                    icon: "timer",
                    tint: .blue
                )
                CalendarMetricTile(
                    title: "Fächer",
                    value: "\(subjectsForSelectedDay().count)",
                    icon: "books.vertical.fill",
                    tint: .green
                )
            }
        }
        .padding(16)
        .background(.white.opacity(0.74))
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .stroke(.white.opacity(0.82), lineWidth: 1)
        )
        .shadow(color: accent.opacity(0.08), radius: 22, x: 0, y: 12)
    }

    private var scopePicker: some View {
        HStack(spacing: 6) {
            ForEach(Scope.allCases) { item in
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        scope = item
                    }
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                        .foregroundStyle(scope == item ? .white : .black.opacity(0.52))
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(scope == item ? accent : .clear)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(.white.opacity(0.74))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.black.opacity(0.04), lineWidth: 1)
        )
    }

    // MARK: - Week strip + Heute-Button

    private var weekStripWithTodayButton: some View {
        HStack(alignment: .center, spacing: 10) {
            WeekStrip(
                selectedDate: $selectedDate,
                displayedWeekStart: $displayedWeekStart,
                events: allEvents,
                accent: accent
            )
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 20, coordinateSpace: .local)
                    .onEnded { value in
                        let dx = value.translation.width
                        guard abs(dx) > 40 else { return }
                        let step = dx < 0 ? 7 : -7
                        let cal = Calendar.current
                        withAnimation(.easeInOut(duration: 0.2)) {
                            displayedWeekStart = cal.date(byAdding: .day, value: step, to: displayedWeekStart) ?? displayedWeekStart
                        }
                        #if os(iOS)
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        #endif
                    }
            )

            Button {
                let today = Calendar.current.startOfDay(for: Date())
                withAnimation(.easeInOut(duration: 0.2)) {
                    selectedDate = today
                    displayedWeekStart = startOfWeek(for: today)
                }
                #if os(iOS)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                #endif
            } label: {
                Image(systemName: "scope")
                    .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 40, height: 44)
                .background(accent)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .shadow(color: accent.opacity(0.25), radius: 8, x: 0, y: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Zu heute springen"))
        }
        .padding(6)
        .background(.white.opacity(0.70))
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Content

    private var content: some View {
        Group {
            switch scope {
            case .day:
                dayView
            case .week:
                weekView
            case .month:
                monthView
            }
        }
    }

    // MARK: - Day View

    private var dayView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {

                daySummaryCard

                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(hourRange, id: \.self) { hour in
                        HourRowModern(
                            hour: hour,
                            events: eventsForHour(hour),
                            onTapEvent: { tapped in
                                selectedEvent = tapped
                            },
                            onTapNote: { tapped in
                                selectedEvent = tapped
                            }
                        )
                        .onDrop(of: [UTType.utf8PlainText], isTargeted: nil) { providers in
                            handleDrop(providers: providers, toHour: hour)
                        }
                    }
                }
                .padding(.bottom, 140)
            }
            .padding(.top, 8)
        }
    }

    private var daySummaryCard: some View {
        SoftCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Tagesplan")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundStyle(.black.opacity(0.9))
                        Text(dayTitle(for: selectedDate))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.44))
                    }
                    Spacer()
                    Image(systemName: eventsForSelectedDate.isEmpty ? "sparkles" : "chart.bar.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(accent)
                        .frame(width: 38, height: 38)
                        .background(accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }

                if eventsForSelectedDate.isEmpty {
                    Text("Keine Lern-Events geplant. Tippe auf Plus, um den Tag zu strukturieren.")
                        .font(.system(size: 14, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.48))
                } else {
                    let mix = learningTypeMix(for: eventsForSelectedDate)
                    HStack(spacing: 10) {
                        MixPill(title: "Zusammenf.", value: mix.summary, tint: accent)
                        MixPill(title: "Üben", value: mix.practice, tint: .green)
                        MixPill(title: "Lernen", value: mix.study, tint: .blue)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: - Week View

    private var weekView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(weekDates(for: selectedDate), id: \.self) { day in
                    let dayEvents = allEvents.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
                        .sorted { $0.date < $1.date }

                    SoftCard {
                        HStack(spacing: 14) {
                            VStack(spacing: 2) {
                                Text(weekdayShort(day))
                                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.42))
                                Text(dayNumber(day))
                                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                                    .foregroundStyle(Calendar.current.isDate(day, inSameDayAs: selectedDate) ? accent : .black.opacity(0.86))
                            }
                            .frame(width: 48, height: 54)
                            .background(Calendar.current.isDate(day, inSameDayAs: selectedDate) ? accent.opacity(0.12) : .black.opacity(0.035))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                            VStack(alignment: .leading, spacing: 6) {
                                if dayEvents.isEmpty {
                                    Text("Keine Lern-Events")
                                        .font(.system(size: 13, weight: .medium, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.42))
                                } else {
                                    Text("\(dayEvents.count) Event(s)")
                                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.86))

                                    HStack(spacing: 6) {
                                        ForEach(uniqueSubjects(from: dayEvents).prefix(4), id: \.id) { s in
                                            TinySubjectDot(color: s.color.color)
                                        }
                                    }
                                }
                            }

                            Spacer()

                            Button {
                                selectedDate = Calendar.current.startOfDay(for: day)
                                scope = .day
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(accent)
                                    .padding(10)
                                    .background(accent.opacity(0.10))
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                Spacer(minLength: 140)
            }
            .padding(.top, 8)
        }
    }

    // MARK: - Month View

    private var monthView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                MonthGrid(selectedDate: $selectedDate, events: allEvents, accent: accent)

                SoftCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Events am \(dayTitle(for: selectedDate))")
                            .font(.system(size: 15, weight: .heavy, design: .rounded))

                        let dayEvents = allEvents.filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }.sorted { $0.date < $1.date }
                        if dayEvents.isEmpty {
                            Text("Keine Lern-Events.")
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(dayEvents.prefix(3)) { e in
                                HStack(spacing: 10) {
                                    TinySubjectDot(color: e.subject.color.color)
                                    Text(title(for: e))
                                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text(timeString(e.date))
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.secondary)
                                    Button {
                                        delete(event: e)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(.red)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                    Button {
                        DispatchQueue.main.async {
                            selectedTab = 3
                            schoolPath.append(SchoolRoute.timetable)
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text("Zum Stundenplan")
                                .font(.system(size: 14, weight: .bold, design: .rounded))
                            Image(systemName: "arrow.right.circle.fill")
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(accent.opacity(0.15))
                        .foregroundStyle(accent)
                        .clipShape(Capsule())
                    }
                    .padding(.top, 4)
                }

                Spacer(minLength: 140)
            }
            .padding(.top, 8)
        }
    }

    // MARK: - Drag & Drop Handling

    private func handleDrop(providers: [NSItemProvider], toHour hour: Int) -> Bool {
        for provider in providers {
            if provider.canLoadObject(ofClass: NSString.self) {
                _ = provider.loadObject(ofClass: NSString.self) { obj, _ in
                    guard
                        let idString = obj as? String,
                        let uuid = UUID(uuidString: idString),
                        let idx = allEvents.firstIndex(where: { $0.id == uuid })
                    else { return }

                    DispatchQueue.main.async {
                        let cal = Calendar.current
                        let event = allEvents[idx]
                        let minutes = cal.component(.minute, from: event.date)
                        let newDateBase = cal.startOfDay(for: selectedDate)
                        if let newDate = cal.date(bySettingHour: hour, minute: minutes, second: 0, of: newDateBase) {
                            allEvents[idx].date = newDate
                            saveEvents()
                        }
                    }
                }
                return true
            }
        }
        return false
    }

    // MARK: - Events data

    private var eventsForSelectedDate: [LearningEvent] {
        allEvents
            .filter { Calendar.current.isDate($0.date, inSameDayAs: selectedDate) }
            .sorted { $0.date < $1.date }
    }

    private var minutesForSelectedDate: Int {
        eventsForSelectedDate.reduce(0) { $0 + $1.durationMinutes }
    }

    private func eventsForHour(_ hour: Int) -> [LearningEvent] {
        let cal = Calendar.current
        return eventsForSelectedDate.filter {
            cal.component(.hour, from: $0.date) == hour
        }
    }

    private func subjectsForSelectedDay() -> [Subject] {
        uniqueSubjects(from: eventsForSelectedDate)
    }

    private func uniqueSubjects(from events: [LearningEvent]) -> [Subject] {
        var seen = Set<UUID>()
        var result: [Subject] = []
        for e in events {
            if !seen.contains(e.subject.id) {
                seen.insert(e.subject.id)
                result.append(e.subject)
            }
        }
        return result
    }

    private func learningTypeMix(for events: [LearningEvent]) -> (summary: Int, practice: Int, study: Int) {
        let total = max(1, events.reduce(0) { $0 + $1.durationMinutes })
        let s = events.filter { $0.type == .summary }.reduce(0) { $0 + $1.durationMinutes }
        let p = events.filter { $0.type == .practice }.reduce(0) { $0 + $1.durationMinutes }
        let st = events.filter { $0.type == .study }.reduce(0) { $0 + $1.durationMinutes }
        return (Int(Double(s) / Double(total) * 100),
                Int(Double(p) / Double(total) * 100),
                Int(Double(st) / Double(total) * 100))
    }

    // MARK: - Floating Add Button

    private var floatingAddButton: some View {
        Button {
            isShowingCreateEvent = true
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(accent)
                .clipShape(Circle())
                .shadow(color: accent.opacity(0.35), radius: 18, x: 0, y: 12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Neues Ereignis hinzufügen"))
        // WICHTIG: erst aktivieren, wenn Fächer geladen sind
        .disabled((user?.subjects.isEmpty ?? true))
    }

    // MARK: - Bindings & Persistence

    private func bindingForEvent(_ event: LearningEvent) -> EventBinding {
        guard let idx = allEvents.firstIndex(where: { $0.id == event.id }) else {
            return EventBinding(
                event: .constant(event),
                notes: .constant(event.notes)
            )
        }
        let eventBinding = Binding<LearningEvent>(
            get: { allEvents[idx] },
            set: { newValue in
                allEvents[idx] = newValue
                saveEvents()
            }
        )
        let notesBinding = Binding<[Note]>(
            get: { allEvents[idx].notes },
            set: { newValue in
                allEvents[idx].notes = newValue
                saveEvents()
            }
        )
        return EventBinding(event: eventBinding, notes: notesBinding)
    }

    private func delete(event: LearningEvent) {
        if let idx = allEvents.firstIndex(where: { $0.id == event.id }) {
            // Optional: gezielt diese Notification entfernen (saveEvents räumt ohnehin auf)
            cancelNotification(for: allEvents[idx])
            allEvents.remove(at: idx)
            saveEvents()
        }
    }

    private func loadUser() {
        if let data = UserDefaults.standard.data(forKey: "userProfile"),
           let loadedUser = try? JSONDecoder().decode(User.self, from: data) {
            user = loadedUser
        }
    }

    // Migration: versuche neues Format (notes), sonst altes Format mit "note" -> "notes" konvertieren
    private func loadEvents() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "learningEvents") {
            // Neues Schema
            if let decoded = try? JSONDecoder().decode([LearningEvent].self, from: data) {
                allEvents = decoded
                // Nach dem Laden Benachrichtigungen neu planen
                rescheduleAllNotifications()
                // Shared Store spiegeln
                SharedStore.writeLearningEvents(allEvents)
                return
            }
            // Altes Schema
            struct OldLearningEvent: Codable {
                var id: UUID
                var subject: Subject
                var type: LearningType
                var date: Date
                var durationMinutes: Int
                var curriculumTopics: [String]
                var checklist: [ChecklistItem]
                var note: OldNote?
                struct OldNote: Codable {
                    var id: UUID
                    var eventID: UUID
                    var type: NoteType
                    var content: NoteContent
                }
            }
            if let oldDecoded = try? JSONDecoder().decode([OldLearningEvent].self, from: data) {
                let migrated: [LearningEvent] = oldDecoded.map { old in
                    var newNotes: [Note] = []
                    if let n = old.note {
                        newNotes = [
                            Note(
                                id: n.id,
                                eventID: old.id,
                                type: n.type,
                                content: n.content,
                                createdAt: old.date
                            )
                        ]
                    }
                    return LearningEvent(
                        id: old.id,
                        subject: old.subject,
                        type: old.type,
                        date: old.date,
                        durationMinutes: old.durationMinutes,
                        curriculumTopics: old.curriculumTopics,
                        checklist: old.checklist,
                        notes: newNotes
                    )
                }
                allEvents = migrated
                saveEvents()
                return
            }
        }
        allEvents = []
        // Auch in diesem Fall: keine Events -> keine Notifications
        rescheduleAllNotifications()
        SharedStore.writeLearningEvents(allEvents)
    }

    private func saveEvents() {
        if let data = try? JSONEncoder().encode(allEvents) {
            UserDefaults.standard.set(data, forKey: "learningEvents")
            NotificationCenter.default.post(name: .learningEventsDidChange, object: nil)
            // Jedes Mal neu planen, damit Änderungen an Zeit/Fach berücksichtigt werden
            rescheduleAllNotifications()
            // App-Group spiegeln + Widgets reloaden
            SharedStore.writeLearningEvents(allEvents)
        }
    }

    // MARK: - Date helpers

    private func weekDates(for date: Date) -> [Date] {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "de_DE")
        cal.firstWeekday = 2 // Montag

        let startOfDay = cal.startOfDay(for: date)
        let weekday = cal.component(.weekday, from: startOfDay)
        let diff = (weekday - cal.firstWeekday + 7) % 7
        let start = cal.date(byAdding: .day, value: -diff, to: startOfDay) ?? startOfDay

        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    private func startOfWeek(for date: Date) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "de_DE")
        cal.firstWeekday = 2 // Montag
        let startOfDay = cal.startOfDay(for: date)
        let weekday = cal.component(.weekday, from: startOfDay)
        let diff = (weekday - cal.firstWeekday + 7) % 7
        return cal.date(byAdding: .day, value: -diff, to: startOfDay) ?? startOfDay
    }

    private func monthTitle(for date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "MMMM yyyy"
        return f.string(from: date).capitalized
    }

    private func dayTitle(for date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "EEEE, d. MMM"
        return f.string(from: date).capitalized
    }

    private func weekdayShort(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "EEE"
        return f.string(from: date).uppercased()
    }

    private func dayNumber(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "d"
        return f.string(from: date)
    }

    private func title(for event: LearningEvent) -> String {
        if let t = event.curriculumTopics.first, !t.isEmpty { return t }
        return "\(event.subject.name) • \(event.type.displayName)"
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    // MARK: - Local Notifications

    private func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
            // Optional: Handle result/logging
        }
    }

    private func rescheduleAllNotifications() {
        let center = UNUserNotificationCenter.current()
        // Wenn die App noch andere Notifications nutzt, könnte man hier gezielt nur unsere entfernen.
        center.removeAllPendingNotificationRequests()
        for event in allEvents {
            scheduleNotification(for: event)
        }
    }

    private func scheduleNotification(for event: LearningEvent) {
        // Nur zukünftige Events planen
        guard event.date > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Lernzeit: \(event.subject.name)"
        // Kurzer, hilfreicher Text
        let topic = event.curriculumTopics.first?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let topic, !topic.isEmpty {
            content.body = "Jetzt \(event.type.displayName) – \(topic)"
        } else {
            content.body = "Jetzt \(event.type.displayName)"
        }
        content.sound = .default

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: event.date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)

        let identifier = "learningEvent.\(event.id.uuidString)"
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)

        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("Notification scheduling failed: \(error)")
            }
        }

        // Zusätzlich 10 Minuten vorher erinnern
        let tenBefore = event.date.addingTimeInterval(-600)
        if tenBefore > Date() {
            let preContent = UNMutableNotificationContent()
            preContent.title = "In 10 Min: \(event.subject.name)"
            preContent.body = "Bereit machen für \(event.type.displayName)"
            preContent.sound = .default
            let preComps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: tenBefore)
            let preTrigger = UNCalendarNotificationTrigger(dateMatching: preComps, repeats: false)
            let preID = "learningEvent.\(event.id.uuidString).pre10"
            let preReq = UNNotificationRequest(identifier: preID, content: preContent, trigger: preTrigger)
            UNUserNotificationCenter.current().add(preReq, withCompletionHandler: nil)
        }
    }

    private func cancelNotification(for event: LearningEvent) {
        let identifier = "learningEvent.\(event.id.uuidString)"
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier, identifier + ".pre10"])
    }

    // MARK: - Live Activities (Event)

    private func startEventLiveActivityIfNeeded() {
        guard #available(iOS 16.1, *) else { return }
        // Finde Event, das in <=10 Minuten beginnt
        let now = Date()
        let soon = allEvents
            .filter { $0.date >= now && $0.date <= now.addingTimeInterval(600) }
            .sorted { $0.date < $1.date }
            .first
        guard let e = soon else { return }

        let tint = tint(for: e.type, subjectColor: e.subject.color.color).toHex()
        let attributes = EventActivityAttributes(
            eventID: e.id,
            subjectName: e.subject.name,
            typeDisplay: e.type.displayName,
            startDate: e.date,
            tintHex: tint
        )
        let secondsUntil = Int(e.date.timeIntervalSince(now))
        let state = EventActivityAttributes.ContentState(secondsUntilStart: max(0, secondsUntil), started: false)

        do {
            _ = try Activity<EventActivityAttributes>.request(attributes: attributes, contentState: state, pushType: nil)
        } catch {
            // ignore if denied
        }
    }

    private func tint(for type: LearningType, subjectColor: Color) -> Color {
        switch type {
        case .summary: return subjectColor
        case .practice: return .green
        case .study: return .blue
        }
    }

    // MARK: - Deep Link handling

    private func handleDeepLinkIfNeeded() {
        guard !deepLinkHandled, let deepID = deepLinkEventID else { return }
        deepLinkHandled = true
        if let target = allEvents.first(where: { $0.id == deepID }) {
            selectedDate = Calendar.current.startOfDay(for: target.date)
            scope = .day
            selectedEvent = target
        }
    }
}

// MARK: - Helper to carry bindings (event + notes array)
private struct EventBinding {
    let event: Binding<LearningEvent>
    let notes: Binding<[Note]>
}

// MARK: - Local UI helpers to satisfy missing symbols

private struct SoftCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(16)
            .background(.white.opacity(0.78))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(.white.opacity(0.75), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.045), radius: 18, x: 0, y: 10)
    }
}

private struct CalendarMetricTile: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 1) {
                Text(value)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.88))
                Text(title)
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.38))
            }
            Spacer(minLength: 0)
        }
        .padding(9)
        .frame(maxWidth: .infinity)
        .background(.black.opacity(0.035))
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }
}

private struct MixPill: View {
    let title: String
    let value: Int // percent 0..100
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .heavy, design: .rounded))
            Text("\(max(0, min(100, value)))%")
                .font(.system(size: 12, weight: .heavy, design: .rounded))
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 9)
        .foregroundStyle(tint)
        .background(tint.opacity(0.12))
        .clipShape(Capsule())
    }
}

private struct TinySubjectDot: View {
    let color: Color
    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 10, height: 10)
            .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1))
    }
}

private struct HourRowModern: View {
    let hour: Int
    let events: [LearningEvent]
    var onTapEvent: (LearningEvent) -> Void
    var onTapNote: (LearningEvent) -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(format: "%02d:00", hour))
                .font(.system(size: 12, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.36))
                .frame(width: 52, alignment: .trailing)
                .padding(.top, events.isEmpty ? 8 : 13)

            if events.isEmpty {
                HStack(spacing: 10) {
                    Circle()
                        .fill(.black.opacity(0.06))
                        .frame(width: 7, height: 7)
                    Rectangle()
                        .fill(.black.opacity(0.045))
                        .frame(height: 1)
                }
                .frame(height: 28)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(events) { e in
                        Button {
                            onTapEvent(e)
                        } label: {
                            HStack(spacing: 8) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(e.subject.color.color.opacity(0.14))
                                        .frame(width: 34, height: 34)
                                    Image(systemName: e.subject.iconName ?? "book.closed.fill")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(e.subject.color.color)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.subject.name)
                                        .font(.system(size: 14, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.86))
                                    Text(titleText(e))
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.43))
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 8)
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(timeString(e.date))
                                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                                        .foregroundStyle(.black.opacity(0.50))
                                    Text("\(e.durationMinutes) Min")
                                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                                        .foregroundStyle(e.subject.color.color)
                                }
                                Button {
                                    onTapNote(e)
                                } label: {
                                    Image(systemName: "note.text")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(10)
                            .background(.white.opacity(0.82))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(e.subject.color.color.opacity(0.16), lineWidth: 1)
                            )
                            .shadow(color: e.subject.color.color.opacity(0.10), radius: 12, x: 0, y: 6)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func timeString(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    private func titleText(_ event: LearningEvent) -> String {
        if let first = event.curriculumTopics.first, !first.isEmpty { return first }
        return event.type.displayName
    }
}

private struct WeekStrip: View {
    @Binding var selectedDate: Date
    @Binding var displayedWeekStart: Date
    let events: [LearningEvent]
    let accent: Color

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { offset in
                let day = Calendar.current.date(byAdding: .day, value: offset, to: displayedWeekStart) ?? displayedWeekStart
                let isSelected = Calendar.current.isDate(day, inSameDayAs: selectedDate)
                let isToday = Calendar.current.isDateInToday(day)
                let count = events.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }.count

                Button {
                    selectedDate = Calendar.current.startOfDay(for: day)
                } label: {
                    VStack(spacing: 6) {
                        Text(weekday(day))
                            .font(.system(size: 11, weight: .heavy, design: .rounded))
                            .foregroundStyle(isSelected ? .white : .black.opacity(0.42))
                        Text(dayNumber(day))
                            .font(.system(size: 15, weight: .heavy, design: .rounded))
                            .foregroundStyle(isSelected ? .white : .black.opacity(0.84))
                        if count > 0 {
                            Circle().fill(isSelected ? .white.opacity(0.9) : accent)
                                .frame(width: 6, height: 6)
                                .opacity(0.9)
                        } else {
                            Circle().fill(.clear).frame(width: 6, height: 6)
                        }
                    }
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(isSelected ? accent : (isToday ? accent.opacity(0.10) : .clear))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(isToday && !isSelected ? accent.opacity(0.22) : .clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func weekday(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "EEEEE"
        return f.string(from: date).uppercased()
    }

    private func dayNumber(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "d"
        return f.string(from: date)
    }
}

private struct MonthGrid: View {
    @Binding var selectedDate: Date
    let events: [LearningEvent]
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Weekday headers
            let headers = ["MO","DI","MI","DO","FR","SA","SO"]
            HStack {
                ForEach(headers, id: \.self) { h in
                    Text(h)
                        .font(.system(size: 11, weight: .heavy, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            // Days grid
            let monthDays = daysInMonthGrid(for: selectedDate)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(monthDays, id: \.self) { day in
                    if let day {
                        let isSelected = Calendar.current.isDate(day, inSameDayAs: selectedDate)
                        let count = events.filter { Calendar.current.isDate($0.date, inSameDayAs: day) }.count

                        Button {
                            selectedDate = Calendar.current.startOfDay(for: day)
                        } label: {
                            VStack(spacing: 6) {
                                Text(dayNumber(day))
                                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                                    .foregroundStyle(isSelected ? .white : .primary)
                                if count > 0 {
                                    Circle().fill(isSelected ? .white.opacity(0.9) : accent)
                                        .frame(width: 5, height: 5)
                                } else {
                                    Color.clear.frame(width: 5, height: 5)
                                }
                            }
                            .frame(height: 40)
                            .frame(maxWidth: .infinity)
                            .background(isSelected ? accent : .white.opacity(0.5))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    } else {
                        Color.clear.frame(height: 40)
                    }
                }
            }
        }
        .padding(12)
        .background(.white.opacity(0.9))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 6)
    }

    private func daysInMonthGrid(for date: Date) -> [Date?] {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "de_DE")
        cal.firstWeekday = 2

        let range = cal.range(of: .day, in: .month, for: date) ?? 1..<31
        guard let firstOfMonth = cal.date(from: cal.dateComponents([.year, .month], from: date)) else { return [] }
        let weekday = cal.component(.weekday, from: firstOfMonth)
        let leading = (weekday - cal.firstWeekday + 7) % 7

        var result: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            if let d = cal.date(byAdding: .day, value: day - 1, to: firstOfMonth) {
                result.append(d)
            }
        }
        // pad to full weeks
        while result.count % 7 != 0 { result.append(nil) }
        return result
    }

    private func dayNumber(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "d"
        return f.string(from: date)
    }
}

private struct CreateEventSheet: View {
    let subjects: [Subject]
    let selectedDate: Date
    let accent: Color
    var onCreate: (LearningEvent) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var subjectIndex: Int = 0
    @State private var type: LearningType = .summary
    @State private var date: Date
    @State private var duration: Int = 30
    @State private var topic: String = ""

    init(subjects: [Subject], selectedDate: Date, accent: Color, onCreate: @escaping (LearningEvent) -> Void) {
        self.subjects = subjects
        self.selectedDate = selectedDate
        self.accent = accent
        self.onCreate = onCreate
        _date = State(initialValue: selectedDate)
    }

    var body: some View {
        NavigationStack {
            Form {
                if subjects.isEmpty {
                    Text("Keine Fächer vorhanden. Bitte im Onboarding Fächer wählen.")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Fach", selection: $subjectIndex) {
                        ForEach(0..<subjects.count, id: \.self) { i in
                            Text(subjects[i].name).tag(i)
                        }
                    }
                }
                Picker("Typ", selection: $type) {
                    ForEach(LearningType.allCases) { t in
                        Text(t.displayName).tag(t)
                    }
                }
                DatePicker("Datum/Zeit", selection: $date)
                Stepper(value: $duration, in: 5...240, step: 5) {
                    Text("Dauer: \(duration) Min")
                }
                TextField("Thema (optional)", text: $topic)
            }
            .navigationTitle("Neues Ereignis")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Anlegen") {
                        guard !subjects.isEmpty else { return }
                        var event = LearningEvent(
                            subject: subjects[subjectIndex],
                            type: type,
                            date: date,
                            durationMinutes: duration,
                            curriculumTopics: [],
                            checklist: [],
                            notes: []
                        )
                        if !topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            event.curriculumTopics = [topic]
                        }
                        onCreate(event)
                        dismiss()
                    }
                    .disabled(subjects.isEmpty)
                }
            }
        }
    }
}

private struct EventDetailSheet: View {
    let event: EventBinding
    let subjects: [Subject]
    var onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                if !subjects.isEmpty {
                    Picker("Fach", selection: Binding(
                        get: { selectedSubjectIndex },
                        set: { idx in
                            if subjects.indices.contains(idx) {
                                var updated = event.event.wrappedValue
                                updated.subject = subjects[idx]
                                event.event.wrappedValue = updated
                            }
                        }
                    )) {
                        ForEach(0..<subjects.count, id: \.self) { i in
                            Text(subjects[i].name).tag(i)
                        }
                    }
                }

                Picker("Typ", selection: Binding(
                    get: { event.event.wrappedValue.type },
                    set: { event.event.wrappedValue.type = $0 }
                )) {
                    ForEach(LearningType.allCases) { t in
                        Text(t.displayName).tag(t)
                    }
                }

                DatePicker("Datum/Zeit", selection: event.event.date)
                Stepper(value: event.event.durationMinutes, in: 5...240, step: 5) {
                    Text("Dauer: \(event.event.wrappedValue.durationMinutes) Min")
                }

                Section("Themen (erstes Thema wird im Kalender angezeigt)") {
                    TextField("Thema hinzufügen", text: Binding(
                        get: { event.event.wrappedValue.curriculumTopics.first ?? "" },
                        set: { new in
                            var arr = event.event.wrappedValue.curriculumTopics
                            if arr.isEmpty { arr = [new] } else { arr[0] = new }
                            event.event.wrappedValue.curriculumTopics = arr
                        }
                    ))
                }
            }
            .navigationTitle("Ereignis")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fertig") { dismiss() }
                }
                ToolbarItem(placement: .destructiveAction) {
                    Button(role: .destructive) {
                        onDelete()
                        dismiss()
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
        }
    }

    private var selectedSubjectIndex: Int {
        guard let idx = subjects.firstIndex(where: { $0.id == event.event.wrappedValue.subject.id }) else { return 0 }
        return idx
    }
}

private extension Notification.Name {
    static let learningEventsDidChange = Notification.Name("learningEventsDidChange")
}
