import SwiftUI
import StoreKit
import UserNotifications

struct SettingsView: View {
    // Persistierte Daten
    @State private var user: User? = nil
    @State private var examDates: [UUID: Date] = [:]

    // Profil-Bearbeitung
    @State private var editableName: String = ""
    @State private var editableGoal: String = ""

    // Notifications prefs
    @AppStorage("notificationsExamsEnabled")       private var notificationsExamsEnabled       = true
    @AppStorage("notificationsEventsEnabled")      private var notificationsEventsEnabled      = true
    @AppStorage("notificationsFocusDailyEnabled")  private var notificationsFocusDailyEnabled  = false
    @AppStorage("notificationsFocusHour")          private var notificationsFocusHour: Int     = 17
    @AppStorage("notificationsFocusMinute")        private var notificationsFocusMinute: Int   = 0

    // UI
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    @State private var showResetConfirm = false

    private let accent = Color.orange

    // MARK: - Body

    var body: some View {
        ZStack {
            Color(white: 0.96).ignoresSafeArea()
            RadialGradient(
                colors: [accent.opacity(0.12), .clear],
                center: .topTrailing,
                startRadius: 40,
                endRadius: 380
            ).ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 28) {

                    // Profil Header
                    if let user = user {
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(accent.opacity(0.15))
                                    .frame(width: 86, height: 86)
                                Text(initials(from: user.name))
                                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                                    .foregroundStyle(accent)
                            }
                            VStack(spacing: 4) {
                                Text(user.name)
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.9))
                                if let goal = user.learningGoal, !goal.isEmpty {
                                    Text("Ziel: \(goal)")
                                        .font(.system(size: 16, weight: .medium, design: .rounded))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.top, 24)
                        .padding(.bottom, 8)
                    }

                    // Profil bearbeiten
                    SettingsCard(title: "Profil bearbeiten") {
                        VStack(spacing: 0) {
                            HStack(spacing: 16) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(accent.opacity(0.15))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "person.fill")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(accent)
                                }
                                TextField("Dein Name", text: $editableName)
                                    .textInputAutocapitalization(.words)
                                    .disableAutocorrection(true)
                                    .font(.system(size: 16, weight: .medium, design: .rounded))
                            }
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)

                            Divider().padding(.leading, 64)

                            HStack(spacing: 16) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(accent.opacity(0.15))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "target")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(accent)
                                }
                                TextField("Ziel (z. B. Abitur 2026)", text: $editableGoal)
                                    .textInputAutocapitalization(.sentences)
                                    .disableAutocorrection(true)
                                    .font(.system(size: 16, weight: .medium, design: .rounded))
                            }
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                        }
                    }

                    // Prüfungstermine
                    SettingsCard(title: "Prüfungstermine") {
                        if let subjects = user?.subjects, !subjects.isEmpty {
                            let examSubjects = subjects.filter { s in
                                SchoolDataManager.shared.abiExams.contains(where: { $0.subjectId == s.id })
                            }
                            if examSubjects.isEmpty {
                                Text("Keine Abiturprüfungsfächer festgelegt.")
                                    .font(.system(size: 15, weight: .medium, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .padding(16)
                            } else {
                                ForEach(Array(examSubjects.enumerated()), id: \.element.id) { index, s in
                                    HStack {
                                        Text(s.name)
                                            .font(.system(size: 16, weight: .medium, design: .rounded))
                                        Spacer()
                                        DatePicker(
                                            "",
                                            selection: Binding(
                                                get: { examDates[s.id] ?? Date() },
                                                set: { examDates[s.id] = $0 }
                                            ),
                                            displayedComponents: [.date]
                                        )
                                        .labelsHidden()
                                        .environment(\.locale, Locale(identifier: "de_DE"))
                                    }
                                    .padding(.vertical, 12)
                                    .padding(.horizontal, 16)

                                    if index < examSubjects.count - 1 {
                                        Divider().padding(.leading, 16)
                                    }
                                }
                            }
                        } else {
                            Text("Keine Prüfungsfächer vorhanden.")
                                .font(.system(size: 15, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(16)
                        }
                    }

                    // Benachrichtigungen
                    SettingsCard(title: "Benachrichtigungen") {
                        SettingsToggleRow(
                            icon: "calendar.badge.clock", iconColor: accent,
                            title: "Prüfungserinnerungen", showDivider: true,
                            isOn: $notificationsExamsEnabled
                        )
                        .onChange(of: notificationsExamsEnabled) { _, newValue in
                            Task { await applyExamNotifications(enabled: newValue) }
                        }

                        SettingsToggleRow(
                            icon: "bell.badge", iconColor: accent,
                            title: "Lern-Event (30 Min vorher)", showDivider: true,
                            isOn: $notificationsEventsEnabled
                        )

                        SettingsToggleRow(
                            icon: "alarm", iconColor: accent,
                            title: "Tägliche Fokus-Erinnerung",
                            showDivider: notificationsFocusDailyEnabled,
                            isOn: $notificationsFocusDailyEnabled
                        )
                        .onChange(of: notificationsFocusDailyEnabled) { _, newValue in
                            Task { await applyDailyFocus(enabled: newValue) }
                        }

                        if notificationsFocusDailyEnabled {
                            HStack {
                                Text("Uhrzeit")
                                    .font(.system(size: 16, weight: .medium, design: .rounded))
                                Spacer()
                                DatePicker(
                                    "Uhrzeit",
                                    selection: Binding(
                                        get: { timeFromHM(notificationsFocusHour, notificationsFocusMinute) },
                                        set: { date in
                                            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
                                            notificationsFocusHour   = c.hour   ?? 17
                                            notificationsFocusMinute = c.minute ?? 0
                                        }
                                    ),
                                    displayedComponents: [.hourAndMinute]
                                )
                                .labelsHidden()
                            }
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                            .onChange(of: notificationsFocusHour)   { _, _ in Task { await applyDailyFocus(enabled: true) } }
                            .onChange(of: notificationsFocusMinute) { _, _ in Task { await applyDailyFocus(enabled: true) } }
                            Divider().padding(.leading, 64)
                        }
                    }

                    // Fächer
                    SettingsCard(title: "Fächer") {
                        NavigationLink(destination: EditSubjectsView()) {
                            HStack(spacing: 16) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(accent.opacity(0.15))
                                        .frame(width: 32, height: 32)
                                    Image(systemName: "books.vertical.fill")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(accent)
                                }
                                Text("Fächer verwalten")
                                    .font(.system(size: 16, weight: .medium, design: .rounded))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.vertical, 12)
                            .padding(.horizontal, 16)
                        }
                        .buttonStyle(.plain)
                    }

                    // App & Daten
                    SettingsCard(title: "App & Daten") {
                        SettingsButtonRow(
                            icon: "star", iconColor: .yellow,
                            title: "App bewerten", titleColor: .primary, showDivider: true
                        ) { requestReview() }

                        SettingsButtonRow(
                            icon: "arrow.counterclockwise", iconColor: .red,
                            title: "App zurücksetzen", titleColor: .red, showDivider: false
                        ) { showResetConfirm = true }
                    }

                    // Feedback & Rechtliches
                    SettingsCard(title: "Feedback & Rechtliches") {
                        SettingsLinkRow(icon: "envelope.badge.fill", iconColor: accent,
                            title: "Ideen & Feedback senden",
                            urlString: "mailto:shopesoreve@gmail.com?subject=AbiKalender%20Feedback%20%26%20Ideen",
                            showDivider: true)
                        SettingsLinkRow(icon: "envelope", iconColor: .blue,
                            title: "Support kontaktieren",
                            urlString: "mailto:shopesoreve@gmail.com", showDivider: true)
                        SettingsLinkRow(icon: "hand.raised", iconColor: .gray,
                            title: "Datenschutz",
                            urlString: "https://movobpcontact-hash.github.io/Abikalender/datenschutz.html",
                            showDivider: true)
                        SettingsLinkRow(icon: "doc.text", iconColor: .gray,
                            title: "Impressum",
                            urlString: "https://movobpcontact-hash.github.io/Abikalender/impressum.html",
                            showDivider: true)
                        SettingsLinkRow(icon: "doc.plaintext", iconColor: .gray,
                            title: "AGB",
                            urlString: "https://movobpcontact-hash.github.io/Abikalender/agb.html",
                            showDivider: false)
                    }

                    Spacer(minLength: 40)
                }
            }
        }
        .navigationTitle("Einstellungen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Speichern") {
                    Task {
                        saveProfileEdits()
                        await saveAllAndRescheduleExamNotificationsIfNeeded()
                    }
                    dismiss()
                }
            }
        }
        .onAppear(perform: loadAll)
        .alert("App wirklich zurücksetzen?", isPresented: $showResetConfirm) {
            Button("Abbrechen", role: .cancel) {}
            Button("Zurücksetzen", role: .destructive) { resetApp(); dismiss() }
        } message: {
            Text("Alle gespeicherten Daten werden gelöscht. Beim nächsten Start beginnt das Onboarding erneut.")
        }
    }

    // MARK: - Daten laden / speichern

    private func loadAll() {
        if let data   = UserDefaults.standard.data(forKey: "userProfile"),
           let loaded = try? JSONDecoder().decode(User.self, from: data) {
            user         = loaded
            editableName = loaded.name
            editableGoal = loaded.learningGoal ?? ""
        } else {
            user = nil; editableName = ""; editableGoal = ""
        }

        if let rawDates = UserDefaults.standard.dictionary(forKey: "examDates") as? [String: Double] {
            var dict: [UUID: Date] = [:]
            for (key, ts) in rawDates {
                if let id = UUID(uuidString: key) { dict[id] = Date(timeIntervalSince1970: ts) }
            }
            examDates = dict
        } else {
            examDates = [:]
        }
    }

    private func saveProfileEdits() {
        guard var current = user else {
            // Kein User vorhanden – minimalen anlegen
            if let data = try? JSONEncoder().encode(
                User(
                    name: editableName.trimmingCharacters(in: .whitespacesAndNewlines),
                    state: .hesse,
                    schoolLevel: .qPhase,
                    subjects: SchoolDataManager.shared.userSubjects,
                    learningGoal: editableGoal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ? nil : editableGoal
                )
            ) {
                UserDefaults.standard.set(data, forKey: "userProfile")
            }
            return
        }
        current.name = editableName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed  = editableGoal.trimmingCharacters(in: .whitespacesAndNewlines)
        current.learningGoal = trimmed.isEmpty ? nil : trimmed
        if let data = try? JSONEncoder().encode(current) {
            UserDefaults.standard.set(data, forKey: "userProfile")
            user = current
        }
    }

    private func saveAll() {
        let rawDates = Dictionary(uniqueKeysWithValues:
            examDates.map { ($0.key.uuidString, $0.value.timeIntervalSince1970) }
        )
        UserDefaults.standard.set(rawDates, forKey: "examDates")
    }

    private func saveAllAndRescheduleExamNotificationsIfNeeded() async {
        saveAll()
        guard notificationsExamsEnabled, let user else { return }
        await NotificationManager.requestAuthorizationIfNeeded()
        let exams: [Exam] = user.subjects.compactMap { s in
            examDates[s.id].map { Exam(name: "Prüfung", subject: s, date: $0) }
        }
        await NotificationManager.rescheduleExamNotifications(for: exams)
    }

    // MARK: - Notifications

    private func applyExamNotifications(enabled: Bool) async {
        await NotificationManager.requestAuthorizationIfNeeded()
        guard let user else { return }
        if enabled {
            let exams: [Exam] = user.subjects.compactMap { s in
                examDates[s.id].map { Exam(name: "Prüfung", subject: s, date: $0) }
            }
            await NotificationManager.rescheduleExamNotifications(for: exams)
        } else {
            await removePendingRequests(prefix: "exam-")
        }
    }

    private func applyDailyFocus(enabled: Bool) async {
        await NotificationManager.requestAuthorizationIfNeeded()
        if enabled {
            await NotificationManager.scheduleDailyFocusReminder(
                hour: notificationsFocusHour, minute: notificationsFocusMinute
            )
        } else {
            await NotificationManager.cancelDailyFocusReminder()
        }
    }

    private func removePendingRequests(prefix: String) async {
        let center   = UNUserNotificationCenter.current()
        let requests = await center.pendingNotificationRequests()
        let ids      = requests.filter { $0.identifier.hasPrefix(prefix) }.map { $0.identifier }
        await center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func timeFromHM(_ h: Int, _ m: Int) -> Date {
        var comps = DateComponents(); comps.hour = h; comps.minute = m
        return Calendar.current.date(from: comps) ?? Date()
    }

    private func resetApp() {
        SchoolDataManager.shared.resetAllData()
        ["userProfile", "examDates", "leistungskurse", "learningEvents", "subjectNotes",
         "customSubjects", "hasOnboarded", "notificationsExamsEnabled",
         "notificationsEventsEnabled", "notificationsFocusDailyEnabled",
         "notificationsFocusHour", "notificationsFocusMinute"
        ].forEach { UserDefaults.standard.removeObject(forKey: $0) }
    }

    // MARK: - Helper

    private func initials(from name: String) -> String {
        let formatter = PersonNameComponentsFormatter()
        if let components = formatter.personNameComponents(from: name) {
            formatter.style = .abbreviated
            return formatter.string(from: components)
        }
        return String(name.prefix(2)).uppercased()
    }
}

// MARK: - SettingsCard

struct SettingsCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .textCase(.uppercase)

            VStack(spacing: 0) { content() }
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.04), radius: 10, y: 4)
        }
        .padding(.horizontal, 18)
    }
}

// MARK: - SettingsToggleRow

struct SettingsToggleRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let showDivider: Bool
    @Binding var isOn: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(iconColor.opacity(0.15))
                        .frame(width: 32, height: 32)
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(iconColor)
                }
                Toggle(isOn: $isOn) {
                    Text(title)
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(.primary)
                }
                .tint(iconColor)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)

            if showDivider { Divider().padding(.leading, 64) }
        }
    }
}

// MARK: - SettingsButtonRow

struct SettingsButtonRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let titleColor: Color
    let showDivider: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(iconColor.opacity(0.15))
                            .frame(width: 32, height: 32)
                        Image(systemName: icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(iconColor)
                    }
                    Text(title)
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(titleColor)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)

                if showDivider { Divider().padding(.leading, 64) }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - SettingsLinkRow

struct SettingsLinkRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    let urlString: String
    let showDivider: Bool

    var body: some View {
        Link(destination: URL(string: urlString)!) {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(iconColor.opacity(0.15))
                            .frame(width: 32, height: 32)
                        Image(systemName: icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(iconColor)
                    }
                    Text(title)
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
                .padding(.vertical, 12)
                .padding(.horizontal, 16)

                if showDivider { Divider().padding(.leading, 64) }
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        SettingsView()
    }
}
