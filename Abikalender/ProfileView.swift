import SwiftUI
import StoreKit
import UserNotifications
import AVFoundation
import CoreImage.CIFilterBuiltins
import Compression
import UIKit

enum ProfileFocusScope: String, CaseIterable, Identifiable {
    case today = "Heute"
    case week = "Woche"
    case month = "Monat"
    case all = "Gesamt"

    var id: String { rawValue }
}

// MARK: - ProfileView
// Ersetzt SettingsView. In HomeView: .navigationDestination(isPresented: $showSettings) { ProfileView() }

struct ProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview

    // User
    @ObservedObject private var schoolData = SchoolDataManager.shared
    @State private var user: User? = nil
    @State private var examDates: [UUID: Date] = [:]
    @State private var showExamSubjectEditor = false
    @State private var selectedFocusScope: ProfileFocusScope = .today
    @State private var showDataTransfer = false

    // Sheet-States
    @State private var showEditName    = false

    // Edit-Felder
    @State private var editedName:  String = ""

    // Einstellungen
    @AppStorage("notificationsExamsEnabled") private var notificationsExamsEnabled: Bool = true
    @AppStorage("notificationsEventsEnabled") private var notificationsEventsEnabled: Bool = true
    @AppStorage("notificationsFocusDailyEnabled") private var notificationsFocusDailyEnabled: Bool = false
    @AppStorage("notificationsFocusHour") private var notificationsFocusHour: Int = 17
    @AppStorage("notificationsFocusMinute") private var notificationsFocusMinute: Int = 0
    @AppStorage("maxExamSubjects") private var maxExamSubjects: Int = 5
    @AppStorage("abiturModeEnabled") private var abiturModeEnabled: Bool = true
    @AppStorage("mockupModeEnabled") private var mockupModeEnabled: Bool = false

    // Danger Zone
    @State private var showDeleteAlert = false

    private let accent     = Color(red: 1.00, green: 0.48, blue: 0.03)
    private let accentSoft = Color(red: 1.00, green: 0.72, blue: 0.20)

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .top) {
            // ── Hintergrund ──────────────────────────────────────────
            LinearGradient(
                colors: [
                    Color(red: 1.00, green: 0.97, blue: 0.93),
                    Color(red: 1.00, green: 0.94, blue: 0.88),
                    Color(red: 1.00, green: 0.98, blue: 0.95)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            RadialGradient(
                colors: [accent.opacity(0.18), .clear],
                center: .topTrailing,
                startRadius: 30,
                endRadius: 420
            )
            .ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {

                    // ── Hero Banner ───────────────────────────────────
                    heroBanner
                        .zIndex(1)

                    // ── Content darunter ─────────────────────────────
                    VStack(spacing: 20) {
                        statsRow
                        focusTrendSection
                        if abiturModeEnabled {
                            examDatesSection
                        }
                        subjectsSection
                        settingsSection
                        appDataSection
                        feedbackLegalSection
                        Spacer(minLength: 40)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 24)
                }
            }
            .ignoresSafeArea(edges: .top)

            if showEditName {
                editNameOverlay
            }
        }
        .navigationBarHidden(true)
        .preferredColorScheme(.light)
        .onAppear {
            disableMockupModeIfNeeded()
            loadUser()
        }
        .onChange(of: abiturModeEnabled) { _, enabled in
            if !enabled {
                showExamSubjectEditor = false
                Task { await removePendingRequests(prefix: "exam-") }
            } else {
                Task { await saveAllAndRescheduleExamNotificationsIfNeeded() }
            }
        }
        .onChange(of: mockupModeEnabled) { _, enabled in
            if enabled {
                schoolData.enableMockupMode()
            } else {
                schoolData.disableMockupMode()
            }
            loadUser()
        }
        // Daten löschen
        .alert("Alle Daten löschen?", isPresented: $showDeleteAlert) {
            Button("Löschen", role: .destructive) { deleteAllData() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle gespeicherten Daten wie Profil, Prüfungsfächer, Termine, Lern-Events und Notizen werden gelöscht. Beim nächsten Start beginnt das Onboarding erneut.")
        }
        .sheet(isPresented: $showDataTransfer) {
            DataTransferQRCodeSheet(
                accent: accent,
                onImportFinished: {
                    schoolData.loadData()
                    loadUser()
                    showDataTransfer = false
                }
            )
        }
    }

    // MARK: - Hero Banner

    private var heroBanner: some View {
        ZStack(alignment: .bottom) {
            // Hintergrund-Blob
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            accent.opacity(0.82),
                            accentSoft.opacity(0.65),
                            Color(red: 1.00, green: 0.92, blue: 0.75).opacity(0.5)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(height: 280)
                .overlay(
                    // Dekoratives Muster
                    ZStack {
                        Circle()
                            .fill(.white.opacity(0.07))
                            .frame(width: 260, height: 260)
                            .offset(x: 120, y: -60)
                        Circle()
                            .fill(.white.opacity(0.05))
                            .frame(width: 180, height: 180)
                            .offset(x: -100, y: 40)
                        Circle()
                            .fill(.white.opacity(0.06))
                            .frame(width: 120, height: 120)
                            .offset(x: 60, y: 80)
                    }
                )
                .clipShape(
                    RoundedCornerShape(radius: 36, corners: [.bottomLeft, .bottomRight])
                )

            VStack {
                HStack {
                    backButton
                    Spacer()
                }
                .padding(.leading, 18)
                .padding(.top, 56)
                Spacer()
            }

            // Profil + Name über dem unteren Rand
            VStack(spacing: 12) {
                profileInitialsImage
                    .frame(width: 100, height: 100)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .stroke(.white, lineWidth: 4)
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                    )
                    .shadow(color: accent.opacity(0.35), radius: 18, y: 8)

                // Name
                VStack(spacing: 4) {
                    Button {
                        editedName = user?.name ?? ""
                        showEditName = true
                    } label: {
                        HStack(spacing: 6) {
                            Text(user?.name ?? "Dein Name")
                                .font(.system(size: 24, weight: .heavy, design: .rounded))
                                .foregroundStyle(.white)
                            Image(systemName: "pencil")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white.opacity(0.7))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 28)
        }
        .frame(height: 280)
    }

    private var backButton: some View {
        Button {
            dismiss()
        } label: {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.85))
                    .frame(width: 40, height: 40)
                    .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(accent)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Stats Row

    private var statsRow: some View {
        HStack(spacing: 12) {
            statTile(
                icon:  "star.fill",
                value: averageGradeText,
                label: "Schnitt",
                color: accent
            )
            statTile(
                icon:  "person.2.wave.2.fill",
                value: "\(oralEntriesThisWeek.count)",
                label: "Mündl. Woche",
                color: Color(red: 0.18, green: 0.74, blue: 0.45)
            )
            statTile(
                icon:  "flame.fill",
                value: "\(currentStreakDays)",
                label: "Streak",
                color: .blue
            )
        }
    }

    private var focusTrendSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Fokus-Trend")

            settingsCard {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 6) {
                        ForEach(ProfileFocusScope.allCases) { scope in
                            Button {
                                selectedFocusScope = scope
                            } label: {
                                Text(scope.rawValue)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(selectedFocusScope == scope ? .white : .black.opacity(0.44))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(selectedFocusScope == scope ? accent : .black.opacity(0.04))
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(accent.opacity(0.12))
                                .frame(width: 44, height: 44)
                            Image(systemName: "timer")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(accent)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(focusDurationLabel(minutes: focusMinutes(for: selectedFocusScope)))
                                .font(.system(size: 26, weight: .heavy, design: .rounded))
                                .foregroundStyle(.black.opacity(0.84))
                                .monospacedDigit()
                            Text("Fokuszeit · \(selectedFocusScope.rawValue)")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.42))
                        }

                        Spacer()
                    }

                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(focusTrendBars, id: \.label) { item in
                            VStack(spacing: 7) {
                                Text(item.minutes > 0 ? shortFocusDurationLabel(minutes: item.minutes) : " ")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.46))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)

                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .fill(accent.opacity(item.minutes > 0 ? 0.85 : 0.16))
                                    .frame(height: max(10, CGFloat(item.minutes) / CGFloat(maxFocusTrendMinutes) * 92))
                                Text(item.label)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.35))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.68)
                            }
                            .frame(maxWidth: .infinity, maxHeight: 124, alignment: .bottom)
                        }
                    }
                }
                .padding(14)
            }
        }
    }

    private func statTile(icon: String, value: String, label: String, color: Color) -> some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.13))
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(color)
            }
            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.85))
            Text(label)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.black.opacity(0.45))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }

    // MARK: - Settings Section

    private var examDatesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionHeader("Prüfungen")
                Spacer()
                if !profileSubjects.isEmpty {
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            showExamSubjectEditor.toggle()
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: showExamSubjectEditor ? "checkmark" : "pencil")
                                .font(.system(size: 11, weight: .heavy))
                            Text(showExamSubjectEditor ? "Fertig" : "Bearbeiten")
                                .font(.system(size: 12, weight: .heavy, design: .rounded))
                        }
                        .foregroundStyle(accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(accent.opacity(0.10))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            settingsCard {
                VStack(spacing: 0) {
                    let subjects = profileSubjects
                    let selectedSubjects = examSubjects

                    if subjects.isEmpty {
                        emptyNavigationRow(
                            icon: "books.vertical.fill",
                            color: accent,
                            title: "Noch keine Prüfungsfächer",
                            subtitle: "Du hast aktuell noch keine Fächer eingetragen. Möchtest du jetzt Fächer anlegen?",
                            actionTitle: "Fächer anlegen",
                            destination: EditSubjectsView()
                        )
                    } else if showExamSubjectEditor {
                        examLimitInfoRow
                        divider
                        examCountStepperRow
                        divider
                        ForEach(Array(subjects.enumerated()), id: \.element.id) { index, subject in
                            examSetupRow(subject: subject)

                            if index < subjects.count - 1 {
                                divider
                            }
                        }
                    } else if selectedSubjects.isEmpty {
                        emptyExamSelectionRow
                    } else {
                        ForEach(Array(selectedSubjects.enumerated()), id: \.element.id) { index, subject in
                            selectedExamDateRow(subject: subject)

                            if index < selectedSubjects.count - 1 {
                                divider
                            }
                        }
                    }
                }
            }
        }
    }

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Benachrichtigungen")

            settingsCard {
                VStack(spacing: 0) {
                    toggleRow(
                        icon: "graduationcap.fill",
                        color: accent,
                        title: "Abitur-Modus",
                        binding: $abiturModeEnabled
                    )

                    if abiturModeEnabled {
                        divider
                        toggleRow(
                            icon:    "calendar.badge.clock",
                            color:   accent,
                            title:   "Prüfungserinnerungen",
                            binding: $notificationsExamsEnabled
                        )
                        .onChange(of: notificationsExamsEnabled) { _, newValue in
                            Task { await applyExamNotifications(enabled: newValue) }
                        }
                    }

                    divider
                    toggleRow(
                        icon:    "bell.badge.fill",
                        color:   accent,
                        title:   "Lern-Event (30 Min vorher)",
                        binding: $notificationsEventsEnabled
                    )

                    divider
                    toggleRow(
                        icon:    "alarm.fill",
                        color:   accent,
                        title:   "Tägliche Fokus-Erinnerung",
                        binding: $notificationsFocusDailyEnabled
                    )
                    .onChange(of: notificationsFocusDailyEnabled) { _, newValue in
                        Task { await applyDailyFocus(enabled: newValue) }
                    }

                    if notificationsFocusDailyEnabled {
                        divider
                        focusTimeRow
                    }
                }
            }
        }
    }

    private var subjectsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Fächer")

            settingsCard {
                navigationRow(
                    icon: "books.vertical.fill",
                    color: accent,
                    title: "Fächer verwalten",
                    destination: EditSubjectsView()
                )
            }
        }
    }

    private var appDataSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("App & Daten")

            settingsCard {
                VStack(spacing: 0) {
                    buttonRow(
                        icon: "star.fill",
                        color: .yellow,
                        title: "App bewerten",
                        titleColor: .black.opacity(0.85)
                    ) {
                        requestReview()
                    }

                    divider

                    buttonRow(
                        icon: "qrcode.viewfinder",
                        color: accent,
                        title: "Daten übertragen",
                        titleColor: .black.opacity(0.85)
                    ) {
                        showDataTransfer = true
                    }

                    divider

                    buttonRow(
                        icon: "arrow.counterclockwise",
                        color: .red,
                        title: "App zurücksetzen",
                        titleColor: .red
                    ) {
                        showDeleteAlert = true
                    }
                }
            }
        }
    }

    private var feedbackLegalSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Feedback & Rechtliches")

            settingsCard {
                VStack(spacing: 0) {
                    linkRow(
                        icon: "envelope.badge.fill",
                        color: accent,
                        title: "Ideen & Feedback senden",
                        urlString: "mailto:shopesoreve@gmail.com?subject=AbiKalender%20Feedback%20%26%20Ideen"
                    )
                    divider
                    linkRow(
                        icon: "envelope.fill",
                        color: .blue,
                        title: "Support kontaktieren",
                        urlString: "mailto:shopesoreve@gmail.com"
                    )
                    divider
                    linkRow(
                        icon: "hand.raised.fill",
                        color: .gray,
                        title: "Datenschutz",
                        urlString: "https://movobpcontact-hash.github.io/Abikalender/datenschutz.html"
                    )
                    divider
                    linkRow(
                        icon: "doc.text.fill",
                        color: .gray,
                        title: "Impressum",
                        urlString: "https://movobpcontact-hash.github.io/Abikalender/impressum.html"
                    )
                    divider
                    linkRow(
                        icon: "doc.plaintext.fill",
                        color: .gray,
                        title: "AGB",
                        urlString: "https://movobpcontact-hash.github.io/Abikalender/agb.html"
                    )
                }
            }
        }
    }

    // MARK: - Danger Zone

    private var dangerZone: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Daten")

            settingsCard {
                Button {
                    showDeleteAlert = true
                } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color.red.opacity(0.12))
                                .frame(width: 36, height: 36)
                            Image(systemName: "trash.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.red)
                        }
                        Text("Alle Daten löschen")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.red)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.red.opacity(0.4))
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }

            // App-Version
            HStack {
                Spacer()
                Text("AbiKalender · v1.0")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.25))
                Spacer()
            }
            .padding(.top, 4)
        }
    }

    // MARK: - Reusable helpers

    private func sectionHeader(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 12, weight: .heavy, design: .rounded))
            .foregroundStyle(.black.opacity(0.35))
        .tracking(1.2)
            .padding(.leading, 4)
    }

    private func settingsCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }

    private func toggleRow(icon: String, color: Color, title: String, subtitle: String? = nil, binding: Binding<Bool>) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(0.13))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(color)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            Toggle("", isOn: binding)
                .tint(color)
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var examCountStepperRow: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(0.13))
                    .frame(width: 36, height: 36)
                Image(systemName: "number")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("Anzahl Prüfungsfächer")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
                Text("Passe an, wie viele Prüfungen du hast.")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }

            Spacer()

            HStack(spacing: 10) {
                stepButton(systemName: "minus") {
                    updateMaxExamSubjects(max(1, maxExamSubjects - 1))
                }
                .disabled(maxExamSubjects <= 1)
                .opacity(maxExamSubjects <= 1 ? 0.4 : 1)

                Text("\(maxExamSubjects)")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.86))
                    .frame(minWidth: 24)

                stepButton(systemName: "plus") {
                    updateMaxExamSubjects(min(profileSubjects.count, maxExamSubjects + 1))
                }
                .disabled(maxExamSubjects >= max(1, profileSubjects.count))
                .opacity(maxExamSubjects >= max(1, profileSubjects.count) ? 0.4 : 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func stepButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.12))
                    .frame(width: 30, height: 30)
                Image(systemName: systemName)
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(accent)
            }
        }
        .buttonStyle(.plain)
    }

    private var examLimitInfoRow: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(0.13))
                    .frame(width: 36, height: 36)
                Image(systemName: "checklist")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text("\(examSubjects.count) von \(maxExamSubjects) Prüfungsfächern")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
                Text("Wähle maximal \(maxExamSubjects) Fächer aus.")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var emptyExamSelectionRow: some View {
        Button {
            withAnimation(.easeOut(duration: 0.18)) {
                showExamSubjectEditor = true
            }
        } label: {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(accent.opacity(0.13))
                        .frame(width: 36, height: 36)
                    Image(systemName: "calendar.badge.plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text("Noch keine Prüfungsfächer")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.85))
                    Text("Wähle bis zu \(maxExamSubjects) Fächer aus, für die du Prüfungstermine festlegen möchtest.")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.45))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Prüfungsfächer auswählen")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                }

                Spacer(minLength: 8)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }

    private func examSetupRow(subject: Subject) -> some View {
        let isSelected = isExamSubject(subject)
        let canSelectMore = examSubjects.count < maxExamSubjects
        let canToggle = isSelected || canSelectMore

        return VStack(spacing: 10) {
            Button {
                toggleExamSubject(subject)
            } label: {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill((isSelected ? accent : Color.gray).opacity(canToggle ? 0.13 : 0.07))
                            .frame(width: 36, height: 36)
                        Image(systemName: isSelected ? "checkmark.seal.fill" : "plus.circle")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(isSelected ? accent : .gray.opacity(canToggle ? 1 : 0.45))
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(subject.name)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.85))

                        Text(examSetupSubtitle(isSelected: isSelected, canSelectMore: canSelectMore))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.42))
                    }

                    Spacer()

                    Image(systemName: isSelected ? "minus.circle.fill" : "plus.circle.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(isSelected ? .red.opacity(0.8) : accent.opacity(canToggle ? 1 : 0.35))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canToggle)

            if isSelected {
                HStack(spacing: 14) {
                    Color.clear
                        .frame(width: 36, height: 1)

                    Text("Termin")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.45))

                    Spacer()

                    DatePicker(
                        "",
                        selection: Binding(
                            get: { examDates[subject.id] ?? Date() },
                            set: { newDate in
                                examDates[subject.id] = newDate
                                Task { await saveAllAndRescheduleExamNotificationsIfNeeded() }
                            }
                        ),
                        displayedComponents: [.date]
                    )
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func selectedExamDateRow(subject: Subject) -> some View {
        let date = examDates[subject.id]
        let isPast = date.map { Calendar.current.startOfDay(for: $0) < Calendar.current.startOfDay(for: Date()) } ?? false

        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill((isPast ? Color.green : accent).opacity(0.13))
                    .frame(width: 36, height: 36)
                Image(systemName: isPast ? "checkmark.seal.fill" : "calendar.badge.clock")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isPast ? .green : accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(subject.name)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
                Text(isPast ? "Geschafft. Stark gemacht." : formattedExamDate(for: subject.id))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(isPast ? .green : .black.opacity(0.42))
            }

            Spacer(minLength: 12)

            DatePicker(
                "",
                selection: Binding(
                    get: { examDates[subject.id] ?? Date() },
                    set: { newDate in
                        examDates[subject.id] = newDate
                        Task { await saveAllAndRescheduleExamNotificationsIfNeeded() }
                    }
                ),
                displayedComponents: [.date]
            )
            .labelsHidden()
            .environment(\.locale, Locale(identifier: "de_DE"))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var focusTimeRow: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(accent.opacity(0.13))
                    .frame(width: 36, height: 36)
                Image(systemName: "clock.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(accent)
            }

            Text("Uhrzeit")
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .foregroundStyle(.black.opacity(0.85))

            Spacer()

            DatePicker(
                "Uhrzeit",
                selection: Binding(
                    get: { timeFromHM(notificationsFocusHour, notificationsFocusMinute) },
                    set: { date in
                        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                        notificationsFocusHour = comps.hour ?? 17
                        notificationsFocusMinute = comps.minute ?? 0
                    }
                ),
                displayedComponents: [.hourAndMinute]
            )
            .labelsHidden()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .onChange(of: notificationsFocusHour) { _, _ in
            Task { await applyDailyFocus(enabled: true) }
        }
        .onChange(of: notificationsFocusMinute) { _, _ in
            Task { await applyDailyFocus(enabled: true) }
        }
    }

    private func buttonRow(
        icon: String,
        color: Color,
        title: String,
        titleColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(color.opacity(0.13))
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(color)
                }

                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(titleColor)

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.22))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }

    private func navigationRow<Destination: View>(
        icon: String,
        color: Color,
        title: String,
        destination: Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(color.opacity(0.13))
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(color)
                }

                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.22))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }

    private func emptyNavigationRow<Destination: View>(
        icon: String,
        color: Color,
        title: String,
        subtitle: String,
        actionTitle: String,
        destination: Destination
    ) -> some View {
        NavigationLink(destination: destination) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(color.opacity(0.13))
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(color)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.85))

                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.45))
                        .fixedSize(horizontal: false, vertical: true)

                    Text(actionTitle)
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(color)
                }

                Spacer(minLength: 10)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.22))
                    .padding(.top, 11)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
        }
        .buttonStyle(.plain)
    }

    private func linkRow(icon: String, color: Color, title: String, urlString: String) -> some View {
        Link(destination: URL(string: urlString)!) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(color.opacity(0.13))
                        .frame(width: 36, height: 36)
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(color)
                }

                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))

                Spacer()

                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.22))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }

    private func emptyInfoRow(icon: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(color.opacity(0.13))
                    .frame(width: 36, height: 36)
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(color)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.85))
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }

            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var divider: some View {
        Rectangle()
            .fill(.black.opacity(0.05))
            .frame(height: 1)
            .padding(.leading, 66)
    }

    @ViewBuilder
    private var profileInitialsImage: some View {
        ZStack {
            Circle().fill(accent.opacity(0.22))
            Text(initials(from: user?.name ?? "A"))
                .font(.system(size: 36, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
        }
    }

    private var editNameOverlay: some View {
        ZStack {
            Color.black.opacity(0.24)
                .ignoresSafeArea()
                .onTapGesture {
                    cancelNameEdit()
                }

            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(accent.opacity(0.14))
                            .frame(width: 42, height: 42)
                        Image(systemName: "person.fill")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Name bearbeiten")
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundStyle(.black.opacity(0.9))
                        Text("So wird dein Profil angezeigt.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundStyle(.black.opacity(0.45))
                    }
                }

                TextField("Dein Name", text: $editedName)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                    .font(.system(size: 18, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(Color.black.opacity(0.045))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                HStack(spacing: 12) {
                    Button {
                        cancelNameEdit()
                    } label: {
                        Text("Abbrechen")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.55))
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(Color.black.opacity(0.06))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        saveNameEdit()
                    } label: {
                        Text("Speichern")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(accent)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(editedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .opacity(editedName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                }
            }
            .padding(20)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.16), radius: 24, x: 0, y: 12)
            .padding(.horizontal, 24)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    // MARK: - Data helpers

    private var averageGradeText: String {
        if abiturModeEnabled {
            return schoolData.abiAverageGrade
        }
        return standardGradeAverageText
    }

    private var standardGradeAverageText: String {
        let values = schoolData.grades.map { $0.grade.numericValue }
        guard !values.isEmpty else { return "Offen" }
        let averagePoints = values.reduce(0, +) / Double(values.count)
        let germanGrade = min(6.0, max(1.0, (17.0 - averagePoints) / 3.0))
        return String(format: "%.1f", germanGrade)
    }

    private var oralEntriesThisWeek: [OralEntry] {
        let calendar = Calendar.current
        let now = Date()
        return schoolData.oralEntries.filter { entry in
            calendar.isDate(entry.date, equalTo: now, toGranularity: .weekOfYear)
            && calendar.isDate(entry.date, equalTo: now, toGranularity: .yearForWeekOfYear)
        }
    }

    private var currentStreakDays: Int {
        let calendar = Calendar.current
        let daySet = Set(schoolData.learningEvents.map { calendar.startOfDay(for: $0.date) })
        var count = 0
        var day = calendar.startOfDay(for: Date())
        while daySet.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    private func focusMinutes(for scope: ProfileFocusScope) -> Int {
        filteredLearningEvents(for: scope).reduce(0) { $0 + $1.durationMinutes }
    }

    private func filteredLearningEvents(for scope: ProfileFocusScope) -> [LearningEvent] {
        let calendar = Calendar.current
        let now = Date()
        return schoolData.learningEvents.filter { event in
            switch scope {
            case .today:
                return calendar.isDateInToday(event.date)
            case .week:
                return calendar.isDate(event.date, equalTo: now, toGranularity: .weekOfYear)
                && calendar.isDate(event.date, equalTo: now, toGranularity: .yearForWeekOfYear)
            case .month:
                return calendar.isDate(event.date, equalTo: now, toGranularity: .month)
                && calendar.isDate(event.date, equalTo: now, toGranularity: .year)
            case .all:
                return true
            }
        }
    }

    private var focusTrendBars: [(label: String, minutes: Int)] {
        let calendar = Calendar.current
        let now = Date()

        switch selectedFocusScope {
        case .today:
            let segments: [(label: String, range: Range<Int>)] = [
                ("Morgen", 5..<11),
                ("Mittag", 11..<14),
                ("Nachm.", 14..<18),
                ("Abend", 18..<24)
            ]
            return segments.map { segment in
                let minutes = schoolData.learningEvents
                    .filter {
                        calendar.isDateInToday($0.date)
                        && segment.range.contains(calendar.component(.hour, from: $0.date))
                    }
                    .reduce(0) { $0 + $1.durationMinutes }
                return (segment.label, minutes)
            }
        case .week:
            var cal = calendar
            cal.firstWeekday = 2
            let weekday = cal.component(.weekday, from: now)
            let diff = (weekday - cal.firstWeekday + 7) % 7
            let weekStart = cal.date(byAdding: .day, value: -diff, to: cal.startOfDay(for: now)) ?? now
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "de_DE")
            formatter.dateFormat = "EEEEE"
            return (0..<7).map { offset in
                let day = cal.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                let minutes = schoolData.learningEvents
                    .filter { cal.isDate($0.date, inSameDayAs: day) }
                    .reduce(0) { $0 + $1.durationMinutes }
                return (formatter.string(from: day).uppercased(), minutes)
            }
        case .month:
            return (0..<4).map { offset in
                let end = calendar.date(byAdding: .day, value: -offset * 7, to: now) ?? now
                let start = calendar.date(byAdding: .day, value: -6, to: end) ?? end
                let minutes = schoolData.learningEvents
                    .filter { $0.date >= calendar.startOfDay(for: start) && $0.date <= end }
                    .reduce(0) { $0 + $1.durationMinutes }
                return ("W\(4 - offset)", minutes)
            }
            .reversed()
            .map { $0 }
        case .all:
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "de_DE")
            formatter.dateFormat = "MMM"

            return (0..<6).reversed().map { offset in
                let monthDate = calendar.date(byAdding: .month, value: -offset, to: now) ?? now
                let comps = calendar.dateComponents([.year, .month], from: monthDate)
                let minutes = schoolData.learningEvents
                    .filter {
                        let eventComps = calendar.dateComponents([.year, .month], from: $0.date)
                        return eventComps.year == comps.year && eventComps.month == comps.month
                    }
                    .reduce(0) { $0 + $1.durationMinutes }
                return (formatter.string(from: monthDate), minutes)
            }
        }
    }

    private var maxFocusTrendMinutes: Int {
        max(1, focusTrendBars.map(\.minutes).max() ?? 1)
    }

    private func focusDurationLabel(minutes: Int) -> String {
        guard minutes > 0 else { return "0m" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        if rest == 0 { return "\(hours)h" }
        return "\(hours)h \(rest)m"
    }

    private func shortFocusDurationLabel(minutes: Int) -> String {
        guard minutes > 0 else { return "0m" }
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let rest = minutes % 60
        if rest == 0 { return "\(hours)h" }
        return "\(hours)h\(rest)"
    }

    private func initials(from name: String) -> String {
        let parts = name.split(separator: " ")
        let first  = parts.first?.first.map(String.init) ?? "A"
        let second = parts.dropFirst().first?.first.map(String.init) ?? ""
        return (first + second).uppercased()
    }

    private func loadUser() {
        guard
            let data = UserDefaults.standard.data(forKey: "userProfile"),
            let loaded = try? JSONDecoder().decode(User.self, from: data)
        else {
            loadExamDates()
            return
        }
        user = loaded
        editedName  = loaded.name
        loadExamDates()
    }

    private func disableMockupModeIfNeeded() {
        guard mockupModeEnabled else { return }
        schoolData.disableMockupMode()
        mockupModeEnabled = false
    }

    private func saveUserField(name: String? = nil) {
        var current = user ?? User(
            name: "",
            state: .hesse,
            schoolLevel: .qPhase,
            subjects: schoolData.userSubjects,
            learningGoal: nil
        )
        if let n = name  { current.name = n }
        if current.subjects.isEmpty {
            current.subjects = schoolData.userSubjects
        }
        if let data = try? JSONEncoder().encode(current) {
            UserDefaults.standard.set(data, forKey: "userProfile")
            user = current
            editedName = current.name
        }
    }

    private func cancelNameEdit() {
        editedName = user?.name ?? ""
        withAnimation(.easeOut(duration: 0.18)) {
            showEditName = false
        }
    }

    private func saveNameEdit() {
        let trimmed = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        saveUserField(name: trimmed)
        withAnimation(.easeOut(duration: 0.18)) {
            showEditName = false
        }
    }

    private var profileSubjects: [Subject] {
        if let subjects = user?.subjects, !subjects.isEmpty {
            return subjects
        }
        return schoolData.userSubjects
    }

    private var examSubjects: [Subject] {
        profileSubjects.filter { subject in
            schoolData.abiExams.contains { $0.subjectId == subject.id }
        }
    }

    private func isExamSubject(_ subject: Subject) -> Bool {
        schoolData.abiExams.contains { $0.subjectId == subject.id }
    }

    private func toggleExamSubject(_ subject: Subject) {
        if let index = schoolData.abiExams.firstIndex(where: { $0.subjectId == subject.id }) {
            schoolData.abiExams.remove(at: index)
            examDates.removeValue(forKey: subject.id)
            schoolData.saveAbiExams()
            Task { await saveAllAndRescheduleExamNotificationsIfNeeded() }
        } else {
            guard schoolData.abiExams.count < maxExamSubjects else { return }
            schoolData.saveAbiExam(AbiExamEntry(subjectId: subject.id, points: 0, multiplier: 4))
        }
    }

    private func updateMaxExamSubjects(_ newValue: Int) {
        let clamped = max(1, min(profileSubjects.count, newValue))
        maxExamSubjects = clamped

        guard schoolData.abiExams.count > clamped else { return }
        let removed = schoolData.abiExams.suffix(schoolData.abiExams.count - clamped)
        removed.forEach { examDates.removeValue(forKey: $0.subjectId) }
        schoolData.abiExams = Array(schoolData.abiExams.prefix(clamped))
        schoolData.saveAbiExams()
        Task { await saveAllAndRescheduleExamNotificationsIfNeeded() }
    }

    private func examSetupSubtitle(isSelected: Bool, canSelectMore: Bool) -> String {
        if isSelected { return "Als Prüfungsfach aktiv" }
        if canSelectMore { return "Als Prüfungsfach hinzufügen" }
        return "Maximal \(maxExamSubjects) Prüfungsfächer möglich"
    }

    private func loadExamDates() {
        guard let rawDates = UserDefaults.standard.dictionary(forKey: "examDates") as? [String: Double] else {
            examDates = [:]
            return
        }

        examDates = rawDates.reduce(into: [:]) { result, item in
            if let id = UUID(uuidString: item.key) {
                result[id] = Date(timeIntervalSince1970: item.value)
            }
        }
    }

    private func saveExamDates() {
        let rawDates = Dictionary(uniqueKeysWithValues:
            examDates.map { ($0.key.uuidString, $0.value.timeIntervalSince1970) }
        )
        UserDefaults.standard.set(rawDates, forKey: "examDates")
    }

    private func saveAllAndRescheduleExamNotificationsIfNeeded() async {
        saveExamDates()

        guard notificationsExamsEnabled else { return }
        let subjects = profileSubjects
        guard !subjects.isEmpty else { return }

        await NotificationManager.requestAuthorizationIfNeeded()
        let exams: [Exam] = subjects.compactMap { subject in
            guard let date = examDates[subject.id] else { return nil }
            return Exam(name: "Prüfung", subject: subject, date: date)
        }
        await NotificationManager.rescheduleExamNotifications(for: exams)
    }

    private func applyExamNotifications(enabled: Bool) async {
        await NotificationManager.requestAuthorizationIfNeeded()

        if enabled {
            let exams: [Exam] = profileSubjects.compactMap { subject in
                guard let date = examDates[subject.id] else { return nil }
                return Exam(name: "Prüfung", subject: subject, date: date)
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
                hour: notificationsFocusHour,
                minute: notificationsFocusMinute
            )
        } else {
            await NotificationManager.cancelDailyFocusReminder()
        }
    }

    private func removeAllOurNotifications() async {
        await removePendingRequests(prefix: "exam-")
        await removePendingRequests(prefix: "event-")
    }

    private func removePendingRequests(prefix: String) async {
        let center = UNUserNotificationCenter.current()
        let requests = await center.pendingNotificationRequests()
        let ids = requests.filter { $0.identifier.hasPrefix(prefix) }.map { $0.identifier }
        await center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func timeFromHM(_ h: Int, _ m: Int) -> Date {
        var comps = DateComponents()
        comps.hour = h
        comps.minute = m
        return Calendar.current.date(from: comps) ?? Date()
    }

    private func formattedExamDate(for subjectId: UUID) -> String {
        guard let date = examDates[subjectId] else { return "Noch kein Termin gesetzt" }
        return date.formatted(.dateTime.day().month(.wide).year().locale(Locale(identifier: "de_DE")))
    }

    private func deleteAllData() {
        // Zurücksetzen der Manager-Daten
        SchoolDataManager.shared.resetAllData()
        Task { await removeAllOurNotifications() }

        // Entferne benutzte UserDefaults-Keys im Projekt
        let keys = [
            "userProfile",
            "subjectNotes",
            "homeWidgets",
            "learningEvents",
            "examDates",
            "leistungskurse",
            "customSubjects",
            "hasOnboarded",
            "notificationsExamsEnabled",
            "notificationsEventsEnabled",
            "notificationsFocusDailyEnabled",
            "notificationsFocusHour",
            "notificationsFocusMinute",
            // Manager-spezifische Keys
            "school_grades",
            "school_oral",
            "school_timetable",
            "school_exams",
            "school_abiexams"
        ]
        keys.forEach { UserDefaults.standard.removeObject(forKey: $0) }
        user = nil
    }
}

// MARK: - QR Data Transfer

private struct DataTransferQRCodeSheet: View {
    let accent: Color
    let onImportFinished: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var transferCode: String?
    @State private var scanMessage = "Scanne den QR-Code des anderen Geräts."
    @State private var importError: String?
    @State private var selectedMode: TransferMode = .send

    private enum TransferMode: String, CaseIterable, Identifiable {
        case send = "Senden"
        case receive = "Empfangen"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 1.00, green: 0.97, blue: 0.93),
                        Color(red: 1.00, green: 0.94, blue: 0.88),
                        Color(red: 1.00, green: 0.98, blue: 0.95)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                VStack(spacing: 18) {
                    Picker("Modus", selection: $selectedMode) {
                        ForEach(TransferMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 18)

                    if selectedMode == .send {
                        sendView
                    } else {
                        receiveView
                    }
                }
                .padding(.top, 18)
            }
            .navigationTitle("Daten übertragen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen") { dismiss() }
                }
            }
            .onAppear {
                transferCode = AbiTransferStore.makeTransferCode()
            }
        }
    }

    private var sendView: some View {
        VStack(spacing: 16) {
            if let transferCode {
                transferCard {
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 14) {
                        Text("Gerät wechseln")
                            .font(.system(size: 24, weight: .heavy, design: .rounded))
                            .foregroundStyle(.black.opacity(0.86))
                            Text("Scanne diesen QR-Code auf dem neuen Gerät. Ein Scan reicht.")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.48))
                            .multilineTextAlignment(.center)

                            QRCodeImageView(text: transferCode)
                            .frame(width: 250, height: 250)
                            .padding(12)
                            .background(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                            Text("Ein QR-Code")
                            .font(.system(size: 13, weight: .heavy, design: .rounded))
                            .foregroundStyle(accent)
                        }
                    }
                }
            } else {
                transferCard {
                    Label("Transfer konnte nicht vorbereitet werden.", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.red)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 18)
    }

    private var receiveView: some View {
        VStack(spacing: 14) {
            QRScannerView { value in
                handleScanned(value)
            }
            .frame(height: 340)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(.white.opacity(0.8), lineWidth: 1)
            )
            .padding(.horizontal, 18)

            transferCard {
                VStack(spacing: 8) {
                    Text(scanMessage)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.82))
                        .multilineTextAlignment(.center)

                    if let importError {
                        Text(importError)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding(.horizontal, 18)

            Spacer()
        }
    }

    private func transferCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .frame(maxWidth: .infinity)
            .padding(18)
            .background(.white.opacity(0.9))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 14, x: 0, y: 8)
    }

    private func handleScanned(_ value: String) {
        guard let payload = AbiTransferStore.parseTransferCode(value) else {
            importError = "Dieser QR-Code gehört nicht zu AbiKalender."
            return
        }

        importError = nil
        scanMessage = "QR-Code erkannt. Daten werden importiert..."

        do {
            try AbiTransferStore.importTransferCode(payload)
            scanMessage = "Import abgeschlossen."
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onImportFinished()
        } catch {
            importError = "Import fehlgeschlagen. Bitte scanne den Code erneut."
        }
    }
}

private enum AbiTransferStore {
    private static let prefix = "ABIK|1"
    private static let maxQRCodeCharacters = 2200
    private static let requiredKeys = [
        "userProfile",
        "hasOnboarded",
        "abiturModeEnabled",
        "abiDoubleWeightLKs",
        "gradeWrittenWeightPercent",
        "maxExamSubjects"
    ]
    private static let optionalKeys = [
        "examDates",
        "school_grades",
        "school_oral",
        "school_timetable",
        "school_exams",
        "school_abiexams"
    ]
    private static var keys: [String] { requiredKeys + optionalKeys }

    private struct Payload: Codable {
        let v: Int
        let t: Double
        let i: [String: String]
    }

    static func makeTransferCode() -> String? {
        let defaults = UserDefaults.standard
        var items: [String: String] = [:]

        for key in requiredKeys {
            guard let object = defaults.object(forKey: key),
                  PropertyListSerialization.propertyList(object, isValidFor: .binary),
                  let data = try? PropertyListSerialization.data(fromPropertyList: object, format: .binary, options: 0)
            else { continue }
            items[key] = data.base64EncodedString()
        }

        for key in optionalKeys {
            guard let object = defaults.object(forKey: key),
                  PropertyListSerialization.propertyList(object, isValidFor: .binary),
                  let data = try? PropertyListSerialization.data(fromPropertyList: object, format: .binary, options: 0)
            else { continue }

            var candidate = items
            candidate[key] = data.base64EncodedString()
            if let code = transferCode(for: candidate), code.count <= maxQRCodeCharacters {
                items = candidate
            }
        }

        return transferCode(for: items)
    }

    private static func transferCode(for items: [String: String]) -> String? {
        let payload = Payload(v: 1, t: Date().timeIntervalSince1970, i: items)
        guard let encoded = try? JSONEncoder().encode(payload),
              let compressed = compress(encoded)
        else { return nil }
        let base64 = compressed.base64EncodedString()
        return "\(prefix)|\(base64)"
    }

    static func parseTransferCode(_ value: String) -> String? {
        let pieces = value.split(separator: "|", maxSplits: 2).map(String.init)
        guard pieces.count == 3,
              pieces[0] == "ABIK",
              pieces[1] == "1"
        else { return nil }
        return pieces[2]
    }

    static func importTransferCode(_ base64: String) throws {
        guard let compressed = Data(base64Encoded: base64),
              let data = decompress(compressed)
        else { throw TransferError.invalidData }

        let payload = try JSONDecoder().decode(Payload.self, from: data)
        let defaults = UserDefaults.standard

        for key in payload.i.keys where keys.contains(key) {
            defaults.removeObject(forKey: key)
        }

        for (key, base64Value) in payload.i where keys.contains(key) {
            guard let itemData = Data(base64Encoded: base64Value) else { continue }
            let object = try PropertyListSerialization.propertyList(from: itemData, options: [], format: nil)
            defaults.set(object, forKey: key)
        }

        SchoolDataManager.shared.loadData()
        NotificationCenter.default.post(name: Notification.Name("learningEventsDidChange"), object: nil)
    }

    private enum TransferError: Error {
        case invalidData
    }

    private static func compress(_ data: Data) -> Data? {
        data.withUnsafeBytes { sourceBuffer in
            guard let source = sourceBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }
            let destinationSize = max(64, data.count + data.count / 10 + 64)
            let destination = UnsafeMutablePointer<UInt8>.allocate(capacity: destinationSize)
            defer { destination.deallocate() }
            let count = compression_encode_buffer(destination, destinationSize, source, data.count, nil, COMPRESSION_LZFSE)
            guard count > 0 else { return nil }
            return Data(bytes: destination, count: count)
        }
    }

    private static func decompress(_ data: Data) -> Data? {
        data.withUnsafeBytes { sourceBuffer in
            guard let source = sourceBuffer.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return nil }
            var destinationSize = max(4096, data.count * 8)

            for _ in 0..<6 {
                let destination = UnsafeMutablePointer<UInt8>.allocate(capacity: destinationSize)
                defer { destination.deallocate() }
                let count = compression_decode_buffer(destination, destinationSize, source, data.count, nil, COMPRESSION_LZFSE)
                if count > 0 {
                    return Data(bytes: destination, count: count)
                }
                destinationSize *= 2
            }
            return nil
        }
    }
}

private struct QRCodeImageView: View {
    let text: String

    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    var body: some View {
        if let image = makeQRCode() {
            Image(uiImage: image)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
        } else {
            Image(systemName: "xmark.octagon.fill")
                .font(.system(size: 54, weight: .bold))
                .foregroundStyle(.red)
        }
    }

    private func makeQRCode() -> UIImage? {
        filter.message = Data(text.utf8)
        filter.correctionLevel = "L"
        guard let outputImage = filter.outputImage else { return nil }
        let transformed = outputImage.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
        guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

private struct QRScannerView: UIViewControllerRepresentable {
    let onScan: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onScan: onScan)
    }

    func makeUIViewController(context: Context) -> ScannerViewController {
        let controller = ScannerViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {}

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        let onScan: (String) -> Void
        private var lastValue: String?
        private var lastScanDate = Date.distantPast

        init(onScan: @escaping (String) -> Void) {
            self.onScan = onScan
        }

        func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
                  object.type == .qr,
                  let value = object.stringValue
            else { return }

            let now = Date()
            guard value != lastValue || now.timeIntervalSince(lastScanDate) > 1.5 else { return }
            lastValue = value
            lastScanDate = now
            DispatchQueue.main.async {
                self.onScan(value)
            }
        }
    }
}

private final class ScannerViewController: UIViewController {
    weak var delegate: AVCaptureMetadataOutputObjectsDelegate?
    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        checkCameraAuthorization()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        session.stopRunning()
    }

    private func checkCameraAuthorization() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            setupScanner()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    if granted {
                        self.setupScanner()
                    } else {
                        self.showCameraMessage("Kamerazugriff verweigert.\nBitte in den Einstellungen erlauben.")
                    }
                }
            }
        case .denied, .restricted:
            showCameraMessage("Kein Kamerazugriff.\nBitte in den Einstellungen erlauben.")
        @unknown default:
            showCameraMessage("Kamera nicht verfügbar")
        }
    }

    private func setupScanner() {
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input)
        else {
            showCameraMessage("Kamera nicht verfügbar")
            return
        }

        session.addInput(input)
        let output = AVCaptureMetadataOutput()
        guard session.canAddOutput(output) else {
            showCameraMessage("QR-Scanner nicht verfügbar")
            return
        }

        session.addOutput(output)
        output.setMetadataObjectsDelegate(delegate, queue: DispatchQueue.main)
        output.metadataObjectTypes = [.qr]

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(layer)
        previewLayer = layer

        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
        }
    }

    private func showCameraMessage(_ text: String) {
        let label = UILabel()
        label.text = text
        label.textColor = .white
        label.numberOfLines = 0
        label.font = .systemFont(ofSize: 16, weight: .bold)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            label.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20)
        ])
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ProfileView()
    }
}
