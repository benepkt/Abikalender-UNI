import SwiftUI
import WidgetKit
import ActivityKit
import UIKit
import UserNotifications
#if canImport(FamilyControls)
import FamilyControls
import ManagedSettings
#endif

struct FocusView: View {
    // MARK: - Theme
    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)
    private let green = Color(red: 0.18, green: 0.74, blue: 0.45)

    // MARK: - Module
    enum FocusModule: String, CaseIterable, Identifiable, Codable {
        case pomodoro = "Pomodoro"
        case single = "Timer"
        case stopwatch = "Stoppuhr"
        var id: String { rawValue }
    }

    enum Phase: String, Codable { case focus, shortBreak, longBreak }

    // MARK: - Persisted Settings
    @AppStorage("focus.module") private var moduleRaw: String = FocusModule.pomodoro.rawValue

    // Fokus‑Dauer je Lern‑Typ (Minuten)
    @AppStorage("focus.duration.summary") private var durationSummary: Int = 25
    @AppStorage("focus.duration.practice") private var durationPractice: Int = 30
    @AppStorage("focus.duration.study") private var durationStudy: Int = 45

    // Pomodoro‑Parameter (Minuten)
    @AppStorage("focus.pomodoro.shortBreak") private var pomodoroShortBreak: Int = 5
    @AppStorage("focus.pomodoro.longBreak") private var pomodoroLongBreak: Int = 15
    @AppStorage("focus.pomodoro.longBreakEvery") private var pomodoroLongEvery: Int = 4
    // Anzahl der Pomodoro‑Runden pro Lauf
    @AppStorage("focus.pomodoro.rounds") private var pomodoroRounds: Int = 4

    // Fachauswahl persistieren (UUID als String)
    @AppStorage("focus.selectedSubjectID") private var selectedSubjectIDRaw: String = ""

    // MARK: - Derived
    private var module: FocusModule {
        FocusModule(rawValue: moduleRaw) ?? .pomodoro
    }
    // Sekundenwerte für die Laufzeitlogik
    private var defaultDurations: [LearningType: Int] {
        [
            .summary: durationSummary * 60,
            .practice: durationPractice * 60,
            .study: durationStudy * 60
        ]
    }

    // MARK: - State
    @State private var selectedType: LearningType = .summary

    @State private var phase: Phase = .focus
    @State private var cycleCount: Int = 0 // abgeschlossene Fokus-Phasen
    @State private var currentRound: Int = 0 // vollständige Pomodoro‑Runden (Fokus + Pause)
    @State private var remainingSeconds: Int = 25 * 60
    @State private var isRunning: Bool = false

    // Hintergrundrobust: Endzeitpunkt und ggf. gepufferte Restzeit bei Pause
    @State private var endDate: Date? = nil
    @State private var pausedRemaining: Int? = nil

    // Akkumulation der tatsächlich geleisteten Fokuszeit (Sekunden)
    @State private var focusPhaseStartDate: Date? = nil
    @State private var sessionFocusAccumulatedSeconds: Int = 0

    // Automatisch weiter (nur Pomodoro sinnvoll)
    @State private var autoStartNextPhase: Bool = true

    // UI
    @State private var showSettings: Bool = false
    @State private var showDurationEditor: Bool = false
    @State private var showAppBlockPicker: Bool = false
    @State private var showStartBlockSheet: Bool = false
    @State private var showFamilyActivityPicker: Bool = false
    @State private var timer: Timer?

    // App‑Blocking (experimental) – user can disable/enable blocking during focus sessions
    @AppStorage("focus.blockAppsEnabled") private var blockAppsEnabled: Bool = false
    @AppStorage("focus.blockedAppIDs") private var blockedAppIDsRaw: String = ""

    #if canImport(FamilyControls)
    @State private var familyActivitySelection = FamilyActivitySelection()
    @State private var familyAuthorizationMessage: String? = nil
    private let managedSettingsStore = ManagedSettingsStore()
    private let familySelectionKey = "focus.familyActivitySelection"
    #endif

    // Live Activity (Fokus)
    @State private var focusActivity: Any?

    @Environment(\.horizontalSizeClass) private var hSizeClass
    @Environment(\.scenePhase) private var scenePhase

    // MARK: - Missing state (fixes build errors)
    @State private var user: User? = nil
    @State private var allEvents: [LearningEvent] = []
    // MARK: - Session Persistence
    private let sessionKey = "focus.session.state"
    private let streakQualifiedDayKey = "focus.streak.qualifiedDay"
    private let minimumCompletedFocusSeconds = 5 * 60

    private struct FocusSessionState: Codable {
        var moduleRaw: String
        var selectedTypeRaw: String
        var phaseRaw: Phase
        var cycleCount: Int
        var currentRound: Int
        var isRunning: Bool
        var endDate: Date?
        var pausedRemaining: Int?
        var lastUpdated: Date
        // Neu: Akkumulation & Start der aktuellen Fokusphase
        var focusPhaseStartDate: Date?
        var sessionFocusAccumulatedSeconds: Int
        // Neu: Fachauswahl
        var selectedSubjectID: UUID?
    }

    // MARK: - Pending Save Prompt (für verpasste Prompts im Hintergrund)
    private let pendingSaveKey = "focus.pendingSaveEnd"      // Double (timeIntervalSince1970)
    private let pendingSaveHandledKey = "focus.pendingSaveHandled" // Bool

    var body: some View {
        ZStack(alignment: .topTrailing) {
            background

            mainContent
                .padding(.horizontal, 26)
                .safeAreaPadding(.horizontal, 8)

            settingsButton

            focusOverlayLayer
        }
        .onAppear {
            selectedType = .summary
            loadUser()
            loadEvents()
            loadFamilyActivitySelectionIfAvailable()
            restoreSessionOrInitialize()
            presentPendingSaveIfDue()
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                catchUpIfNeeded(now: Date())
                refreshRemainingFromEndDate()
                if isRunning { startUITicker() }
                presentPendingSaveIfDue()
            case .background, .inactive:
                stopUITicker()
            @unknown default:
                break
            }
        }
        .onChange(of: moduleRaw) { _, _ in
            if !isRunning {
                resetForCurrentSelection()
                saveSessionState()
            }
        }
        .onChange(of: durationSummary) { _, _ in if !isRunning && phase == .focus { resetForCurrentSelection(); saveSessionState() } }
        // Native Sheets nur noch für System-/Fallback-Picker. Start und Zeit nutzen eigene Overlays.
        .sheet(isPresented: $showSettings) { settingsSheet }
        .sheet(isPresented: $showAppBlockPicker) { appBlockPickerSheet }
        #if canImport(FamilyControls)
        .familyActivityPicker(
            isPresented: $showFamilyActivityPicker,
            selection: $familyActivitySelection
        )
        .onChange(of: familyActivitySelection) { _, _ in
            saveFamilyActivitySelectionIfAvailable()
            if isRunning {
                applyFamilyShieldingIfAvailable()
            }
        }
        #endif
        .preferredColorScheme(.light)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: showDurationEditor)
        .animation(.spring(response: 0.34, dampingFraction: 0.86), value: showStartBlockSheet)
    }

    // MARK: - Ausgelagerte Sheet‑Inhalte

    private var settingsSheet: some View {
        FocusSettingsSheet(
            moduleRaw: $moduleRaw,
            durationSummary: $durationSummary,
            durationPractice: $durationPractice,
            durationStudy: $durationStudy,
            pomodoroShortBreak: $pomodoroShortBreak,
            pomodoroLongBreak: $pomodoroLongBreak,
            pomodoroLongEvery: $pomodoroLongEvery,
            pomodoroRounds: $pomodoroRounds,
            accent: accent
        )
    }

    private var durationEditorSheet: some View {
        FocusDurationEditorSheet(
            module: module,
            phase: phase,
            durationSummary: $durationSummary,
            pomodoroShortBreak: $pomodoroShortBreak,
            pomodoroLongBreak: $pomodoroLongBreak,
            accent: accent
        ) {
            if !isRunning {
                resetForCurrentSelection()
                saveSessionState()
            }
            showDurationEditor = false
        } onClose: {
            showDurationEditor = false
        }
    }

    private var appBlockPickerSheet: some View {
        FocusAppBlockPickerSheet(
            isEnabled: $blockAppsEnabled,
            selectedIDs: Binding(
                get: { selectedBlockedAppIDs },
                set: { newValue in
                    // Write directly to @AppStorage-backed keys to avoid mutating self in this closure
                    let raw = newValue.sorted().joined(separator: ",")
                    UserDefaults.standard.set(raw, forKey: "focus.blockedAppIDs")
                    UserDefaults.standard.set(!newValue.isEmpty, forKey: "focus.blockAppsEnabled")
                }
            ),
            familySelection: familySelectionBinding,
            authorizationMessage: familyAuthorizationMessage,
            accent: accent
        ) {
            Task { await requestScreenTimeAccessAndShowPicker() }
        } onDone: {
            saveFamilyActivitySelectionIfAvailable()
            applyFamilyShieldingIfAvailable()
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var startBlockSheet: some View {
        FocusStartBlockSheet(
            hasSelection: hasBlockingSelection,
            selectionSummary: startBlockingSelectionSummary,
            authorizationMessage: familyAuthorizationMessage,
            accent: accent
        ) {
            showStartBlockSheet = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                Task { await requestScreenTimeAccessAndShowPicker() }
            }
        } startWithBlocking: {
            guard hasBlockingSelection else {
                showStartBlockSheet = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    Task { await requestScreenTimeAccessAndShowPicker() }
                }
                return
            }
            blockAppsEnabled = true
            showStartBlockSheet = false
            startTimer()
        } startWithoutBlocking: {
            blockAppsEnabled = false
            showStartBlockSheet = false
            startTimer()
        }
    }

    @ViewBuilder
    private var focusOverlayLayer: some View {
        if showDurationEditor {
            FocusCustomBottomOverlay {
                showDurationEditor = false
            } content: {
                durationEditorSheet
            }
            .zIndex(40)
        }

        if showStartBlockSheet {
            FocusCustomBottomOverlay {
                showStartBlockSheet = false
            } content: {
                startBlockSheet
            }
            .zIndex(45)
        }
    }

    // MARK: - Extracted subviews to help type checker

    @ViewBuilder
    private var mainContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                modeSelectorView
                timerPanel
                controlsView
                focusStatsRow
                Spacer(minLength: 20)
            }
            .padding(.top, 16)
            .padding(.bottom, 26)
        }
    }

    private var modeSelectorView: some View {
        Menu {
            ForEach(FocusModule.allCases) { item in
                Button {
                    guard !isRunning else { return }
                    moduleRaw = item.rawValue
                    resetForCurrentSelection()
                    saveSessionState()
                } label: {
                    Label(item.rawValue, systemImage: modeIcon(for: item))
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: modeIcon(for: module))
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(accent)
                    .frame(width: 38, height: 38)
                    .background(accent.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(module.rawValue)
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.82))
                    Text(isRunning ? "Modus nach dem Stoppen änderbar" : "Tippe zum Moduswechsel")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                }

                Spacer()

                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.28))
            }
            .padding(14)
            .background(.white.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.black.opacity(0.06), lineWidth: 0.5)
            )
        }
        .disabled(isRunning)
    }

    private var timerPanel: some View {
        VStack(spacing: 16) {
            Button {
                if canEditDisplayedTime {
                    showDurationEditor = true
                }
            } label: {
                ZStack {
                    Circle()
                        .stroke(phaseColor.opacity(0.12), lineWidth: 12)
                        .frame(width: 270, height: 270)
                    Circle()
                        .trim(from: 0, to: timerProgress)
                        .stroke(phaseColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .frame(width: 270, height: 270)
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.2), value: timerProgress)
                    VStack(spacing: 8) {
                        Text(timeString(from: displayedSeconds))
                            .font(.system(size: 54, weight: .bold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.82))
                            .monospacedDigit()
                        Text(phaseStatusText)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(phaseColor.opacity(0.9))
                        if canEditDisplayedTime {
                            Label("Zeit bearbeiten", systemImage: "slider.horizontal.3")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.42))
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(!canEditDisplayedTime)
            .accessibilityLabel("Zeit bearbeiten")
            .padding(.top, 12)

            if module == .pomodoro {
                roundDotsView
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    private var roundDotsView: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(1, pomodoroRounds), id: \.self) { index in
                Circle()
                    .fill(roundDotColor(for: index))
                    .frame(width: 8, height: 8)
            }
        }
    }

    private var autoStartToggleView: some View {
        Toggle(isOn: $autoStartNextPhase) {
            Text("Nächste Phase automatisch starten")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.black.opacity(0.6))
        }
        .toggleStyle(.switch)
        .tint(phaseColor)
        .padding(.top, -4)
        .padding(.horizontal, 8)
        .disabled(module == .single)
    }

    @ViewBuilder
    private var controlsView: some View {
        HStack(spacing: 10) {
            if isRunning {
                Button {
                    if canCompleteRunningSession {
                        completeRunningFocusSession()
                    } else {
                        abandonFocusSession()
                    }
                } label: {
                    abandonControlLabel(
                        title: canCompleteRunningSession ? "Beenden" : "Aufgeben",
                        icon: canCompleteRunningSession ? "checkmark" : "xmark",
                        isCompletion: canCompleteRunningSession
                    )
                }
                .buttonStyle(.plain)
            } else {
                Button { beginStartFlow() } label: {
                    primaryControlLabel(title: startTitle, icon: "play.fill")
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var appBlockingRow: some View {
        Button {
            Task { await openAppBlockingSetup() }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(accent.opacity(0.12))
                        .frame(width: 34, height: 34)
                    Image(systemName: "lock.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(accent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Apps sperren")
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.75))
                    Text(appBlockingSubtitle)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.4))
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.black.opacity(0.24))
            }
            .padding(.vertical, 13)
            .padding(.horizontal, 16)
            .background(.white.opacity(0.75))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(.black.opacity(0.07), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private var focusStatsRow: some View {
        HStack(spacing: 10) {
            focusStatCard(value: focusDurationLabel(todayFocusMinutes), label: "Heute fokussiert")
            focusStatCard(value: "\(currentStreakDays) 🔥", label: "Tage Streak")
        }
    }

    private var settingsButton: some View {
        EmptyView()
    }

    // MARK: - Computed

    private var shouldOfferSaveOnStop: Bool {
        switch module {
        case .stopwatch:
            return sessionFocusAccumulatedSeconds > 0 || remainingSeconds > 0
        case .single:
            return phase == .focus
        case .pomodoro:
            // Nur in Pausen anbieten
            return phase == .shortBreak || phase == .longBreak
        }
    }

    private var phaseTitle: String {
        switch module {
        case .stopwatch:
            return "Stoppuhr"
        case .single:
            return "Fokus"
        case .pomodoro:
            switch phase {
            case .focus: return "Fokus"
            case .shortBreak: return "Kurzpause"
            case .longBreak: return "Lange Pause"
            }
        }
    }

    private var phaseColor: Color {
        switch phase {
        case .focus: return accent
        case .shortBreak: return .mint
        case .longBreak: return .purple
        }
    }

    private var startTitle: String {
        switch module {
        case .stopwatch:
            return "Start"
        case .single:
            return "Start"
        case .pomodoro:
            switch phase {
            case .focus: return "Start Fokus"
            case .shortBreak: return "Start Kurzpause"
            case .longBreak: return "Start Lange Pause"
            }
        }
    }

    private var selectedSubject: Subject? {
        guard let user else { return fallbackFocusSubject }
        if let id = selectedSubjectID, let s = user.subjects.first(where: { $0.id == id }) { return s }
        return user.subjects.first ?? fallbackFocusSubject
    }
    private var selectedSubjectID: UUID? {
        get { UUID(uuidString: selectedSubjectIDRaw) }
        set {
            if let id = newValue {
                selectedSubjectIDRaw = id.uuidString
            } else {
                selectedSubjectIDRaw = ""
            }
        }
    }

    // MARK: - Background

    private var background: some View {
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
        .overlay(
            RadialGradient(
                colors: [phaseColor.opacity(0.16), .clear],
                center: .topTrailing,
                startRadius: 40,
                endRadius: 380
            )
            .ignoresSafeArea()
        )
    }

    // MARK: - Controls UI

    private var displayedSeconds: Int {
        remainingSeconds
    }

    private var hasSessionProgress: Bool {
        if module == .stopwatch {
            return remainingSeconds > 0 || sessionFocusAccumulatedSeconds > 0
        }
        return remainingSeconds < currentPhaseDuration || sessionFocusAccumulatedSeconds > 0
    }

    private var currentFocusSessionSeconds: Int {
        if isRunning, let start = focusPhaseStartDate {
            return sessionFocusAccumulatedSeconds + max(0, Int(Date().timeIntervalSince(start)))
        }
        return sessionFocusAccumulatedSeconds
    }

    private var canCompleteRunningSession: Bool {
        currentFocusSessionSeconds >= minimumCompletedFocusSeconds
    }

    private var canEditDisplayedTime: Bool {
        !isRunning && module != .stopwatch
    }

    private var selectedBlockedAppIDs: Set<String> {
        get {
            Set(blockedAppIDsRaw.split(separator: ",").map(String.init))
        }
        set {
            blockedAppIDsRaw = newValue.sorted().joined(separator: ",")
            blockAppsEnabled = !newValue.isEmpty
        }
    }

    private var selectedBlockedApps: [FocusBlockedApp] {
        FocusBlockedApp.presets.filter { selectedBlockedAppIDs.contains($0.id) }
    }

    private var appBlockingSubtitle: String {
        #if canImport(FamilyControls)
        if blockAppsEnabled, !familyActivitySelection.applicationTokens.isEmpty || !familyActivitySelection.categoryTokens.isEmpty {
            let total = familyActivitySelection.applicationTokens.count + familyActivitySelection.categoryTokens.count
            return total == 1 ? "1 Screen-Time Auswahl aktiv" : "\(total) Screen-Time Auswahlen aktiv"
        }
        #endif
        guard blockAppsEnabled else { return "Apps auswählen, die im Fokus stören" }
        if selectedBlockedApps.isEmpty { return "Keine Apps ausgewählt" }
        if selectedBlockedApps.count <= 2 {
            return selectedBlockedApps.map(\.name).joined(separator: ", ")
        }
        return "\(selectedBlockedApps.count) Apps ausgewählt"
    }

    private var hasBlockingSelection: Bool {
        #if canImport(FamilyControls)
        return !familyActivitySelection.applicationTokens.isEmpty
            || !familyActivitySelection.categoryTokens.isEmpty
            || !familyActivitySelection.webDomainTokens.isEmpty
        #else
        return !selectedBlockedAppIDs.isEmpty
        #endif
    }

    private var startBlockingSelectionSummary: String {
        #if canImport(FamilyControls)
        let total = familyActivitySelection.applicationTokens.count
            + familyActivitySelection.categoryTokens.count
            + familyActivitySelection.webDomainTokens.count
        if total > 0 {
            return total == 1 ? "1 Auswahl gespeichert" : "\(total) Auswahlen gespeichert"
        }
        #endif
        if selectedBlockedApps.isEmpty {
            return "Noch keine Apps ausgewählt"
        }
        if selectedBlockedApps.count <= 2 {
            return selectedBlockedApps.map(\.name).joined(separator: ", ")
        }
        return "\(selectedBlockedApps.count) Apps ausgewählt"
    }

    private var familySelectionBinding: Binding<Any?> {
        Binding<Any?>(
            get: {
                #if canImport(FamilyControls)
                return familyActivitySelection
                #else
                return nil
                #endif
            },
            set: { value in
                #if canImport(FamilyControls)
                if let selection = value as? FamilyActivitySelection {
                    familyActivitySelection = selection
                    blockAppsEnabled = !selection.applicationTokens.isEmpty || !selection.categoryTokens.isEmpty || !selection.webDomainTokens.isEmpty
                }
                #endif
            }
        )
    }

    private var currentPhaseDuration: Int {
        if module == .stopwatch { return max(1, remainingSeconds) }
        return phaseDuration(for: phase, cycleCount: cycleCount)
    }

    private var timerProgress: CGFloat {
        if module == .stopwatch {
            let maxSeconds = max(1, durationSummary * 60)
            return min(1, CGFloat(remainingSeconds) / CGFloat(maxSeconds))
        }
        let total = max(1, currentPhaseDuration)
        return min(1, max(0, CGFloat(total - remainingSeconds) / CGFloat(total)))
    }

    private var phaseStatusText: String {
        if module == .stopwatch {
            return isRunning ? "Stoppuhr läuft" : "Bereit"
        }
        if isRunning { return "\(phaseTitle) läuft" }
        return phaseTitle
    }

    private var todayFocusMinutes: Int {
        let calendar = Calendar.current
        return allEvents
            .filter { calendar.isDateInToday($0.date) }
            .reduce(0) { $0 + $1.durationMinutes }
    }

    private var completedRoundsToday: Int {
        let calendar = Calendar.current
        return allEvents.filter { calendar.isDateInToday($0.date) }.count
    }

    private var currentStreakDays: Int {
        let cal = Calendar.current
        let daysSet = Set(allEvents.map { cal.startOfDay(for: $0.date) })
        var count = 0
        var day = cal.startOfDay(for: Date())
        while daysSet.contains(day) {
            count += 1
            guard let previous = cal.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    private var fallbackFocusSubject: Subject {
        Subject(
            name: "Fokus",
            color: ColorData(color: accent),
            isLK: false,
            excludedTerms: nil,
            iconName: "timer",
            notes: nil,
            room: nil,
            teacher: nil
        )
    }

    private func primaryControlLabel(title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
            Text(title)
                .font(.system(size: 16, weight: .bold, design: .rounded))
        }
            .font(.system(size: 18, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(phaseColor)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func secondaryControlLabel(icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(.black.opacity(0.52))
            .frame(width: 52, height: 52)
            .background(.white.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(.black.opacity(0.08), lineWidth: 0.5)
            )
    }

    private func abandonControlLabel(title: String, icon: String, isCompletion: Bool = false) -> some View {
        let controlColor = isCompletion ? green : Color.red

        return HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold))
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
        }
        .foregroundStyle(isCompletion ? .white : controlColor.opacity(0.82))
        .frame(maxWidth: .infinity)
        .frame(height: 50)
        .background(isCompletion ? controlColor : .white.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(controlColor.opacity(isCompletion ? 0.0 : 0.14), lineWidth: 0.8)
        )
        .shadow(color: isCompletion ? controlColor.opacity(0.24) : .clear, radius: 14, x: 0, y: 8)
    }

    private func focusStatCard(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .foregroundStyle(.black.opacity(0.4))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 13)
        .padding(.horizontal, 14)
        .background(.white.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.black.opacity(0.07), lineWidth: 0.5)
        )
    }

    private func focusDurationLabel(_ minutes: Int) -> String {
        guard minutes > 0 else { return "0m" }
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        if rest == 0 { return "\(hours)h" }
        return "\(hours)h \(rest)m"
    }

    private func roundDotColor(for index: Int) -> Color {
        if index < currentRound { return accent }
        if index == currentRound { return accent.opacity(0.4) }
        return .black.opacity(0.1)
    }

    private func toggleTimerFromCenter() {
        if isRunning {
            pauseTimer()
        } else {
            beginStartFlow()
        }
    }

    private func beginStartFlow() {
        guard !isRunning else { return }
        showStartBlockSheet = true
    }

    private func modeIcon(for item: FocusModule) -> String {
        switch item {
        case .pomodoro: return "timer"
        case .single: return "clock"
        case .stopwatch: return "stopwatch"
        }
    }

    private func tint(for type: LearningType) -> Color {
        switch type {
        case .summary: return accent
        case .practice: return green
        case .study: return .blue
        }
    }

    private func localLabel(for type: LearningType) -> String {
        switch type {
        case .summary: return "Zusammenfassung"
        case .practice: return "Üben"
        case .study: return "Lernen"
        }
    }

    // MARK: - Timer / Modules (endDate-basiert)

    private func startUITicker() {
        stopUITicker()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            tick()
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func stopUITicker() {
        timer?.invalidate()
        timer = nil
    }

    private func startTimer() {
        guard !isRunning else { return }
        isRunning = true
        applyFamilyShieldingIfAvailable()

        let now = Date()
        if module == .stopwatch {
            focusPhaseStartDate = now
            endDate = nil
            pausedRemaining = nil
            startUITicker()
            startOrUpdateFocusActivity()
            saveSessionState()
            return
        }

        let base = pausedRemaining ?? remainingSeconds
        endDate = now.addingTimeInterval(TimeInterval(base))
        pausedRemaining = nil

        // Start der Fokus-Akkumulation, falls wir in einer Fokusphase starten
        if phase == .focus {
            focusPhaseStartDate = now
        }

        // Pending‑Save Markierung:
        if module == .single, phase == .focus {
            markPendingSaveScheduled(for: endDate)
        }
        if module == .pomodoro, (phase == .shortBreak || phase == .longBreak) {
            // Diese Pause schließt Runde (currentRound + 1) ab.
            if (currentRound + 1) >= max(1, pomodoroRounds) {
                markPendingSaveScheduled(for: endDate)
            } else {
                markPendingSaveHandled()
            }
        }

        startUITicker()
        startOrUpdateFocusActivity()
        schedulePhaseEndNotification()
        saveSessionState()
    }

    private func pauseTimer() {
        guard isRunning else { return }
        isRunning = false

        // Akkumulation bis jetzt
        accumulateElapsedFocusIfNeeded(now: Date())
        clearFamilyShieldingIfAvailable()

        if module == .stopwatch {
            remainingSeconds = sessionFocusAccumulatedSeconds
            pausedRemaining = nil
            endDate = nil
            stopUITicker()
            updateFocusActivity()
            saveSessionState()
            return
        }

        refreshRemainingFromEndDate()
        pausedRemaining = remainingSeconds
        endDate = nil

        stopUITicker()
        updateFocusActivity()
        cancelPhaseEndNotification()
        saveSessionState()
    }

    private func stopTimer() {
        // Akkumulation bis jetzt
        accumulateElapsedFocusIfNeeded(now: Date())

        isRunning = false
        pausedRemaining = nil
        endDate = nil
        stopUITicker()
        endFocusActivity()
        clearFamilyShieldingIfAvailable()
        cancelPhaseEndNotification()
        saveSessionState()
    }

    private func abandonFocusSession() {
        isRunning = false
        stopUITicker()
        endFocusActivity()
        clearFamilyShieldingIfAvailable()
        cancelPhaseEndNotification()
        resetForCurrentSelection()
        saveSessionState()
    }

    private func completeRunningFocusSession() {
        accumulateElapsedFocusIfNeeded(now: Date())
        isRunning = false
        stopUITicker()
        endFocusActivity()
        clearFamilyShieldingIfAvailable()
        cancelPhaseEndNotification()
        finishFocusSession()
        resetForCurrentSelection()
        saveSessionState()
    }

    private func tick() {
        if module == .stopwatch {
            if let start = focusPhaseStartDate {
                remainingSeconds = sessionFocusAccumulatedSeconds + max(0, Int(Date().timeIntervalSince(start)))
            }
            updateFocusActivity()
            return
        }

        refreshRemainingFromEndDate()

        guard remainingSeconds > 0 else {
            // Phase beendet
            stopUITicker()
            isRunning = false
            clearFamilyShieldingIfAvailable()
            #if os(iOS)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            #endif

            switch module {
            case .stopwatch:
                remainingSeconds = sessionFocusAccumulatedSeconds
                endFocusActivity()
                cancelPhaseEndNotification()
                finishFocusSession()
                saveSessionState()

            case .single:
                // Single: volle Fokusdauer zur Session addieren (exakt)
                sessionFocusAccumulatedSeconds += (defaultDurations[selectedType] ?? 25 * 60)
                focusPhaseStartDate = nil

                endFocusActivity()
                cancelPhaseEndNotification()
                finishFocusSession()
                phase = .focus
                remainingSeconds = (defaultDurations[selectedType] ?? 25 * 60)
                endDate = nil
                saveSessionState()

            case .pomodoro:
                if phase == .focus {
                    // Fokus abgeschlossen -> volle Fokusdauer addieren
                    sessionFocusAccumulatedSeconds += (defaultDurations[selectedType] ?? 25 * 60)
                    focusPhaseStartDate = nil

                    // Fokus abgeschlossen -> Zähler hoch, in Pause wechseln
                    cycleCount += 1
                    advancePhase() // setzt Pause + Dauer
                    saveSessionState()
                    if autoStartNextPhase {
                        startTimer()
                    } else {
                        updateFocusActivity()
                    }
                } else {
                    // Pause beendet -> eine Runde ist fertig
                    currentRound += 1
                    if currentRound >= max(1, pomodoroRounds) {
                        // Session komplett -> speichern anbieten und stoppen
                        endFocusActivity()
                        cancelPhaseEndNotification()
                        finishFocusSession()

                        // Für den nächsten Start vorbereiten
                        phase = .focus
                        remainingSeconds = (defaultDurations[selectedType] ?? 25 * 60)
                        endDate = nil
                        isRunning = false
                        clearFamilyShieldingIfAvailable()
                        saveSessionState()
                    } else {
                        // Weitere Runde starten/vorbereiten
                        phase = .focus
                        remainingSeconds = (defaultDurations[selectedType] ?? 25 * 60)
                        endDate = nil
                        isRunning = false
                        clearFamilyShieldingIfAvailable()
                        saveSessionState()
                        if autoStartNextPhase {
                            startTimer()
                        } else {
                            updateFocusActivity()
                        }
                    }
                }
            }
            return
        }
        updateFocusActivity()
    }

    private func refreshRemainingFromEndDate() {
        guard module != .stopwatch else { return }
        if let end = endDate {
            let diff = Int(end.timeIntervalSinceNow.rounded(.down))
            remainingSeconds = max(0, diff)
        }
    }

    private func advancePhase() {
        switch module {
        case .stopwatch:
            phase = .focus
            remainingSeconds = sessionFocusAccumulatedSeconds
        case .single:
            phase = .focus
            remainingSeconds = (defaultDurations[selectedType] ?? 25 * 60)
        case .pomodoro:
            switch phase {
            case .focus:
                if cycleCount % max(1, pomodoroLongEvery) == 0 {
                    phase = .longBreak
                    remainingSeconds = max(1, pomodoroLongBreak * 60)
                } else {
                    phase = .shortBreak
                    remainingSeconds = max(1, pomodoroShortBreak * 60)
                }
            case .shortBreak, .longBreak:
                phase = .focus
                remainingSeconds = (defaultDurations[selectedType] ?? 25 * 60)
            }
        }
        endDate = nil
        cancelPhaseEndNotification()
        if phase == .focus && !isRunning {
            markPendingSaveHandled()
        }
    }

    private func resetForCurrentSelection() {
        phase = .focus
        cycleCount = 0
        currentRound = 0
        isRunning = false
        stopUITicker()
        pausedRemaining = nil
        endDate = nil
        remainingSeconds = module == .stopwatch ? 0 : (defaultDurations[selectedType] ?? 25 * 60)
        focusPhaseStartDate = nil
        sessionFocusAccumulatedSeconds = 0
        endFocusActivity()
        clearFamilyShieldingIfAvailable()
        cancelPhaseEndNotification()
        markPendingSaveHandled()
    }

    private func timeString(from seconds: Int) -> String {
        let m = max(0, seconds) / 60
        let s = max(0, seconds) % 60
        return String(format: "%02d:%02d", m, s)
    }

    // MARK: - Catch‑Up Logik

    private func phaseDuration(for phase: Phase, cycleCount: Int) -> Int {
        switch module {
        case .stopwatch:
            return max(1, remainingSeconds)
        case .single:
            return (defaultDurations[selectedType] ?? 25 * 60)
        case .pomodoro:
            switch phase {
            case .focus:
                return (defaultDurations[selectedType] ?? 25 * 60)
            case .shortBreak:
                return max(1, pomodoroShortBreak * 60)
            case .longBreak:
                return max(1, pomodoroLongBreak * 60)
            }
        }
    }

    private func nextPhaseInfo(current: Phase, cycleCount: Int) -> (next: Phase, focusCompleted: Bool, breakCompleted: Bool) {
        switch module {
        case .stopwatch:
            return (.focus, false, false)
        case .single:
            return (.focus, true, false)
        case .pomodoro:
            switch current {
            case .focus:
                let nextIsLong = (cycleCount % max(1, pomodoroLongEvery) == 0)
                return (nextIsLong ? .longBreak : .shortBreak, true, false)
            case .shortBreak, .longBreak:
                return (.focus, false, true)
            }
        }
    }

    private func catchUpIfNeeded(now: Date) {
        guard isRunning, let savedEnd = endDate else { return }

        if module == .single {
            if now >= savedEnd {
                // Fokus lief durch, volle Dauer addieren
                sessionFocusAccumulatedSeconds += (defaultDurations[selectedType] ?? 25 * 60)
                focusPhaseStartDate = nil

                isRunning = false
                endDate = nil
                remainingSeconds = (defaultDurations[selectedType] ?? 25 * 60)
                endFocusActivity()
                clearFamilyShieldingIfAvailable()
                cancelPhaseEndNotification()
                finishFocusSession()
                saveSessionState()
            } else {
                // Laufende Fokusphase: Start rekonstruieren, falls nicht gesetzt
                if phase == .focus, focusPhaseStartDate == nil {
                    let total = (defaultDurations[selectedType] ?? 25 * 60)
                    let elapsed = max(0, total - Int(savedEnd.timeIntervalSince(now)))
                    focusPhaseStartDate = now.addingTimeInterval(TimeInterval(-elapsed))
                }
            }
            return
        }

        // Pomodoro: iterativ vorblättern
        var currentPhase = phase
        var end = savedEnd
        var cc = cycleCount
        var rounds = currentRound

        while now >= end {
            let info = nextPhaseInfo(current: currentPhase, cycleCount: cc)
            if info.focusCompleted {
                // Eine Fokusphase wurde vollständig abgeschlossen -> volle Dauer addieren
                sessionFocusAccumulatedSeconds += (defaultDurations[selectedType] ?? 25 * 60)
                cc += 1
            }

            if info.breakCompleted {
                rounds += 1
                if rounds >= max(1, pomodoroRounds) {
                    // Session abgeschlossen
                    isRunning = false
                    endDate = nil
                    phase = .focus
                    cycleCount = cc
                    currentRound = rounds
                    remainingSeconds = (defaultDurations[selectedType] ?? 25 * 60)
                    endFocusActivity()
                    clearFamilyShieldingIfAvailable()
                    cancelPhaseEndNotification()
                    finishFocusSession()
                    saveSessionState()
                    return
                }
            }

            currentPhase = info.next
            let dur = phaseDuration(for: currentPhase, cycleCount: cc)
            end = end.addingTimeInterval(TimeInterval(dur))
        }

        // Noch laufende Phase mit Endzeit in der Zukunft
        phase = currentPhase
        cycleCount = cc
        currentRound = rounds
        endDate = end
        remainingSeconds = max(0, Int(end.timeIntervalSince(now)))
        isRunning = true

        // Laufende Fokusphase: Start rekonstruieren
        if phase == .focus {
            let total = (defaultDurations[selectedType] ?? 25 * 60)
            let elapsed = max(0, total - remainingSeconds)
            focusPhaseStartDate = now.addingTimeInterval(TimeInterval(-elapsed))
        } else {
            focusPhaseStartDate = nil
        }

        startOrUpdateFocusActivity()
        schedulePhaseEndNotification()
        saveSessionState()
    }

    // MARK: - Local Notification zum Phasenende

    private func schedulePhaseEndNotification() {
        guard let end = endDate else { return }
        Task {
            await NotificationManager.requestAuthorizationIfNeeded()
            let center = UNUserNotificationCenter.current()

            let content = UNMutableNotificationContent()
            switch phase {
            case .focus:
                content.title = "Fokus beendet"
                content.body = module == .pomodoro ? "Zeit für eine Pause." : "Gute Arbeit!"
            case .shortBreak, .longBreak:
                content.title = "Pause beendet"
                content.body = "Weiter geht’s mit Fokus."
            }
            content.sound = .default

            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: end)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: "focus-phase-end", content: content, trigger: trigger)
            do {
                try await center.add(request)
            } catch {
                // ignore
            }
        }
    }

    private func cancelPhaseEndNotification() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["focus-phase-end"])
    }

    // MARK: - Pending Save Prompt Helpers

    private func markPendingSaveScheduled(for end: Date?) {
        guard let end else { return }
        let ts = end.timeIntervalSince1970
        UserDefaults.standard.set(ts, forKey: pendingSaveKey)
        UserDefaults.standard.set(false, forKey: pendingSaveHandledKey)
    }

    private func markPendingSaveHandled() {
        UserDefaults.standard.set(true, forKey: pendingSaveHandledKey)
        UserDefaults.standard.removeObject(forKey: pendingSaveKey)
    }

    private func presentPendingSaveIfDue() {
        let defaults = UserDefaults.standard
        let handled = defaults.bool(forKey: pendingSaveHandledKey)
        let ts = defaults.double(forKey: pendingSaveKey)
        guard !handled, ts > 0 else { return }
        let end = Date(timeIntervalSince1970: ts)
        if Date() >= end {
            finishFocusSession()
        }
    }

    // MARK: - Session Persistence

    private func saveSessionState() {
        let state = FocusSessionState(
            moduleRaw: moduleRaw,
            selectedTypeRaw: selectedType.rawValue,
            phaseRaw: phase,
            cycleCount: cycleCount,
            currentRound: currentRound,
            isRunning: isRunning,
            endDate: endDate,
            pausedRemaining: pausedRemaining,
            lastUpdated: Date(),
            focusPhaseStartDate: focusPhaseStartDate,
            sessionFocusAccumulatedSeconds: sessionFocusAccumulatedSeconds,
            selectedSubjectID: selectedSubjectID
        )
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: sessionKey)
        }
    }

    private func loadSessionState() -> FocusSessionState? {
        guard let data = UserDefaults.standard.data(forKey: sessionKey),
              let decoded = try? JSONDecoder().decode(FocusSessionState.self, from: data)
        else { return nil }
        return decoded
    }

    private func restoreSessionOrInitialize() {
        if let saved = loadSessionState() {
            selectedType = .summary
            phase = saved.phaseRaw
            cycleCount = saved.cycleCount
            currentRound = saved.currentRound
            isRunning = saved.isRunning
            endDate = saved.endDate
            pausedRemaining = saved.pausedRemaining
            focusPhaseStartDate = saved.focusPhaseStartDate
            sessionFocusAccumulatedSeconds = saved.sessionFocusAccumulatedSeconds
            if let sid = saved.selectedSubjectID {
                selectedSubjectIDRaw = sid.uuidString
            }

            if isRunning {
                if module == .stopwatch {
                    if let start = focusPhaseStartDate {
                        remainingSeconds = sessionFocusAccumulatedSeconds + max(0, Int(Date().timeIntervalSince(start)))
                    } else {
                        focusPhaseStartDate = Date()
                    }
                    startUITicker()
                } else {
                    catchUpIfNeeded(now: Date())
                    refreshRemainingFromEndDate()
                    if remainingSeconds > 0 {
                    // sicherstellen: laufende Fokusphase Start rekonstruieren
                        if phase == .focus, focusPhaseStartDate == nil, let end = endDate {
                            let total = (defaultDurations[selectedType] ?? 25 * 60)
                            let now = Date()
                            let elapsed = max(0, total - Int(end.timeIntervalSince(now)))
                            focusPhaseStartDate = now.addingTimeInterval(TimeInterval(-elapsed))
                        }
                        startUITicker()
                    }
                }
            } else {
                if let pr = pausedRemaining {
                    remainingSeconds = max(0, pr)
                } else {
                    remainingSeconds = module == .stopwatch ? sessionFocusAccumulatedSeconds : (defaultDurations[selectedType] ?? 25 * 60)
                }
            }
            if isRunning {
                startOrUpdateFocusActivity()
            } else {
                endInactiveFocusActivitiesIfNeeded()
            }
        } else {
            resetForCurrentSelection()
            saveSessionState()
        }
    }

    // MARK: - Persistence (User/Events)

    private func loadUser() {
        if let data = UserDefaults.standard.data(forKey: "userProfile"),
           let loadedUser = try? JSONDecoder().decode(User.self, from: data) {
            user = loadedUser
            // Fallback: wenn noch kein Fach gewählt ist, nimm das erste
            if selectedSubjectID == nil, let first = loadedUser.subjects.first {
                selectedSubjectIDRaw = first.id.uuidString
            }
        }
    }

    private func loadEvents() {
        if let data = UserDefaults.standard.data(forKey: "learningEvents"),
           let decoded = try? JSONDecoder().decode([LearningEvent].self, from: data) {
            allEvents = decoded
        }
    }

    private func saveEvents() {
        if let data = try? JSONEncoder().encode(allEvents) {
            UserDefaults.standard.set(data, forKey: "learningEvents")
            NotificationCenter.default.post(name: Notification.Name("learningEventsDidChange"), object: nil)
            SharedStore.writeLearningEvents(allEvents)
        }
    }

    private func saveSessionAsEvent() {
        // Runde die tatsächlich geleistete Fokuszeit (Sekunden) auf Minuten
        let minutes = max(1, Int(round(Double(sessionFocusAccumulatedSeconds) / 60.0)))
        guard minutes > 0 else {
            // Nichts gelernt -> nur zurücksetzen
            resetAccumulation()
            return
        }
        let subject = selectedSubject ?? fallbackFocusSubject

        let event = LearningEvent(
            subject: subject,
            type: selectedType,
            date: Date(),
            durationMinutes: minutes,
            curriculumTopics: [],
            checklist: [],
            notes: []
        )
        allEvents.append(event)
        saveEvents()
        // Nach dem Speichern: Akkumulation zurücksetzen
        resetAccumulation()
    }

    private func finishFocusSession() {
        guard sessionFocusAccumulatedSeconds >= minimumCompletedFocusSeconds else {
            resetAccumulation()
            markPendingSaveHandled()
            return
        }

        postFocusSuccessFeedback()
        triggerStreakCelebrationIfQualified()
        saveSessionAsEvent()
        markPendingSaveHandled()
    }

    private func resetAccumulation() {
        sessionFocusAccumulatedSeconds = 0
        focusPhaseStartDate = nil
        saveSessionState()
    }

    private func triggerStreakCelebrationIfQualified() {
        let minutes = Int(Double(sessionFocusAccumulatedSeconds) / 60.0)
        guard minutes >= 10 else { return }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date()).timeIntervalSince1970
        let previous = UserDefaults.standard.double(forKey: streakQualifiedDayKey)
        if previous != today {
            UserDefaults.standard.set(today, forKey: streakQualifiedDayKey)
        }
        NotificationCenter.default.post(
            name: Notification.Name("streak.celebration.requested"),
            object: nil,
            userInfo: ["minutes": minutes]
        )
    }

    private func postFocusSuccessFeedback() {
        let minutes = max(5, Int(round(Double(sessionFocusAccumulatedSeconds) / 60.0)))
        #if os(iOS)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif

        NotificationCenter.default.post(
            name: Notification.Name("focus.success.requested"),
            object: nil,
            userInfo: ["minutes": minutes]
        )
    }

    // MARK: - Live Activity (Fokus)

    private func startOrUpdateFocusActivity() {
        guard #available(iOS 16.1, *),
              isRunning,
              phase == .focus || phase == .shortBreak || phase == .longBreak
        else { return }
        if focusActivity == nil {
            startFocusActivityIfPossible()
        } else {
            updateFocusActivity()
        }
    }

    private func startFocusActivityIfPossible() {
        guard #available(iOS 16.1, *) else { return }
        guard isRunning else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            print("Focus Live Activity konnte nicht starten: Live Activities sind auf diesem Gerät deaktiviert.")
            return
        }

        let existingActivities = Activity<FocusActivityAttributes>.activities
        if let existing = existingActivities.first {
            focusActivity = existing
            let state = focusActivityState(isRunningOverride: isRunning)
            Task {
                for duplicate in existingActivities.dropFirst() {
                    await duplicate.end(using: state, dismissalPolicy: ActivityUIDismissalPolicy.immediate)
                }
                await existing.update(using: state)
            }
            return
        }

        let tint = tint(for: selectedType).toHex()
        let attrs = FocusActivityAttributes(
            subjectName: nil,
            typeDisplay: module.rawValue,
            tintHex: tint
        )
        let state = focusActivityState(isRunningOverride: isRunning)
        do {
            let activity = try Activity<FocusActivityAttributes>.request(attributes: attrs, contentState: state, pushType: nil)
            focusActivity = activity
        } catch {
            print("Focus Live Activity konnte nicht starten: \(error.localizedDescription)")
        }
    }

    private func updateFocusActivity() {
        guard #available(iOS 16.1, *), let activity = focusActivity as? Activity<FocusActivityAttributes> else { return }
        let state = focusActivityState(isRunningOverride: isRunning)
        Task {
            await activity.update(using: state)
        }
    }

    private func endFocusActivity() {
        guard #available(iOS 16.1, *) else { return }
        let state = focusActivityState(isRunningOverride: false)
        Task {
            if let activity = focusActivity as? Activity<FocusActivityAttributes> {
                await activity.end(using: state, dismissalPolicy: ActivityUIDismissalPolicy.immediate)
            }
            for activity in Activity<FocusActivityAttributes>.activities {
                await activity.end(using: state, dismissalPolicy: ActivityUIDismissalPolicy.immediate)
            }
        }
        focusActivity = nil
    }

    private func endInactiveFocusActivitiesIfNeeded() {
        guard #available(iOS 16.1, *) else { return }
        guard !isRunning else {
            limitRunningFocusActivitiesToOne()
            return
        }
        let state = focusActivityState(isRunningOverride: false)
        Task {
            for activity in Activity<FocusActivityAttributes>.activities {
                await activity.end(using: state, dismissalPolicy: ActivityUIDismissalPolicy.immediate)
            }
        }
        focusActivity = nil
    }

    private func limitRunningFocusActivitiesToOne() {
        guard #available(iOS 16.1, *) else { return }
        let activities = Activity<FocusActivityAttributes>.activities
        guard let primary = activities.first else {
            focusActivity = nil
            return
        }

        focusActivity = primary
        let state = focusActivityState(isRunningOverride: isRunning)
        Task {
            for duplicate in activities.dropFirst() {
                await duplicate.end(using: state, dismissalPolicy: ActivityUIDismissalPolicy.immediate)
            }
            await primary.update(using: state)
        }
    }

    @available(iOS 16.1, *)
    private func focusActivityState(isRunningOverride: Bool) -> FocusActivityAttributes.ContentState {
        let now = Date()
        let start: Date
        let end: Date
        let countsDown: Bool

        if module == .stopwatch {
            start = focusPhaseStartDate ?? now.addingTimeInterval(TimeInterval(-max(0, remainingSeconds)))
            end = Date.distantFuture
            countsDown = false
        } else {
            end = endDate ?? now.addingTimeInterval(TimeInterval(max(0, remainingSeconds)))
            start = now
            countsDown = true
        }

        return FocusActivityAttributes.ContentState(
            remainingSeconds: remainingSeconds,
            isRunning: isRunningOverride,
            phase: phase.rawValue,
            moduleDisplay: module.rawValue,
            phaseDisplay: phaseTitle,
            currentRound: currentRound,
            totalRounds: max(1, pomodoroRounds),
            timerStartDate: start,
            timerEndDate: end,
            countsDown: countsDown
        )
    }

    // MARK: - Akkumulations‑Helper

    private func accumulateElapsedFocusIfNeeded(now: Date) {
        guard phase == .focus, let start = focusPhaseStartDate else { return }
        let elapsed = max(0, Int(now.timeIntervalSince(start)))
        sessionFocusAccumulatedSeconds += elapsed
        focusPhaseStartDate = nil
    }

    private func persistSelectedSubjectID() {
        if let id = selectedSubjectID {
            selectedSubjectIDRaw = id.uuidString
        } else {
            selectedSubjectIDRaw = ""
        }
        saveSessionState()
    }

    private func loadFamilyActivitySelectionIfAvailable() {
        #if canImport(FamilyControls)
        guard let data = UserDefaults.standard.data(forKey: familySelectionKey),
              let decoded = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data)
        else { return }
        familyActivitySelection = decoded
        #endif
    }

    private func saveFamilyActivitySelectionIfAvailable() {
        #if canImport(FamilyControls)
        if let data = try? JSONEncoder().encode(familyActivitySelection) {
            UserDefaults.standard.set(data, forKey: familySelectionKey)
        }
        blockAppsEnabled = !familyActivitySelection.applicationTokens.isEmpty
            || !familyActivitySelection.categoryTokens.isEmpty
            || !familyActivitySelection.webDomainTokens.isEmpty
        #endif
    }

    private func applyFamilyShieldingIfAvailable() {
        #if canImport(FamilyControls)
        guard blockAppsEnabled else {
            clearFamilyShieldingIfAvailable()
            return
        }

        managedSettingsStore.shield.applications = familyActivitySelection.applicationTokens.isEmpty ? nil : familyActivitySelection.applicationTokens
        managedSettingsStore.shield.applicationCategories = familyActivitySelection.categoryTokens.isEmpty ? nil : .specific(familyActivitySelection.categoryTokens)
        managedSettingsStore.shield.webDomains = familyActivitySelection.webDomainTokens.isEmpty ? nil : familyActivitySelection.webDomainTokens
        #endif
    }

    private func clearFamilyShieldingIfAvailable() {
        #if canImport(FamilyControls)
        managedSettingsStore.shield.applications = nil
        managedSettingsStore.shield.applicationCategories = nil
        managedSettingsStore.shield.webDomains = nil
        #endif
    }

    private func requestScreenTimeAccessAndApplySelection() async {
        #if canImport(FamilyControls)
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            await MainActor.run {
                familyAuthorizationMessage = nil
                blockAppsEnabled = true
                saveFamilyActivitySelectionIfAvailable()
                applyFamilyShieldingIfAvailable()
            }
        } catch {
            await MainActor.run {
                familyAuthorizationMessage = "Screen-Time-Zugriff wurde nicht erlaubt."
            }
        }
        #endif
    }

    private func requestScreenTimeAccessAndShowPicker() async {
        #if canImport(FamilyControls)
        if AuthorizationCenter.shared.authorizationStatus == .approved {
            await MainActor.run {
                familyAuthorizationMessage = nil
                showFamilyActivityPicker = true
            }
            return
        }

        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            await MainActor.run {
                familyAuthorizationMessage = nil
                showFamilyActivityPicker = true
            }
        } catch {
            await MainActor.run {
                familyAuthorizationMessage = "Screen-Time-Zugriff wurde nicht erlaubt."
            }
        }
        #endif
    }

    private func openAppBlockingSetup() async {
        #if canImport(FamilyControls)
        if AuthorizationCenter.shared.authorizationStatus == .approved {
            await MainActor.run {
                familyAuthorizationMessage = nil
                showFamilyActivityPicker = true
            }
            return
        }

        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            await MainActor.run {
                familyAuthorizationMessage = nil
                showFamilyActivityPicker = true
            }
        } catch {
            await MainActor.run {
                familyAuthorizationMessage = "Screen-Time-Zugriff wurde nicht erlaubt."
                showAppBlockPicker = true
            }
        }
        #else
        await MainActor.run {
            showAppBlockPicker = true
        }
        #endif
    }
}

// MARK: - Focus Duration Editor

private struct FocusDurationEditorSheet: View {
    let module: FocusView.FocusModule
    let phase: FocusView.Phase
    @Binding var durationSummary: Int
    @Binding var pomodoroShortBreak: Int
    @Binding var pomodoroLongBreak: Int
    let accent: Color
    var onDone: () -> Void
    var onClose: () -> Void

    @State private var draftMinutes: Int = 25

    private var title: String {
        switch module {
        case .pomodoro:
            switch phase {
            case .focus: return "Fokuszeit"
            case .shortBreak: return "Kurzpause"
            case .longBreak: return "Lange Pause"
            }
        case .single:
            return "Timer"
        case .stopwatch:
            return "Stoppuhr"
        }
    }

    private var value: Binding<Int> {
        switch phase {
        case .focus:
            return $durationSummary
        case .shortBreak:
            return $pomodoroShortBreak
        case .longBreak:
            return $pomodoroLongBreak
        }
    }

    private var presets: [Int] {
        switch module {
        case .stopwatch:
            return []
        case .pomodoro:
            switch phase {
            case .focus:
                return [15, 20, 25, 30, 45, 60]
            case .shortBreak:
                return [3, 5, 7, 10, 15]
            case .longBreak:
                return [10, 15, 20, 25, 30]
            }
        case .single:
            return [10, 15, 25, 30, 45, 60, 90, 120]
        }
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Text("\(title) bearbeiten")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.84))
                Text("Wähle, wie lange diese Phase laufen soll.")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.44))
            }

            HStack(spacing: 16) {
                Button {
                    draftMinutes = max(1, draftMinutes - stepSize)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 52, height: 52)
                }
                .buttonStyle(.plain)

                VStack(spacing: 2) {
                    Text("\(draftMinutes)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                        .monospacedDigit()
                    Text("Minuten")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.38))
                }
                .frame(maxWidth: .infinity)

                Button {
                    draftMinutes = min(180, draftMinutes + stepSize)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .frame(width: 52, height: 52)
                }
            }
            .foregroundStyle(.black.opacity(0.62))
            .background(.white.opacity(0.78))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                ForEach(presets, id: \.self) { minutes in
                    Button {
                        draftMinutes = minutes
                    } label: {
                        Text("\(minutes)m")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(draftMinutes == minutes ? .white : .black.opacity(0.62))
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(draftMinutes == minutes ? accent : .white.opacity(0.72))
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }

            Slider(value: Binding(
                get: { Double(draftMinutes) },
                set: { draftMinutes = Int($0.rounded()) }
            ), in: 1...180, step: 1)
            .tint(accent)

            Button {
                value.wrappedValue = draftMinutes
                onDone()
            } label: {
                Text("Übernehmen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(18)
        .onAppear {
            draftMinutes = value.wrappedValue
        }
    }

    private var stepSize: Int {
        if phase == .shortBreak { return 1 }
        return 5
    }
}

// MARK: - App Blocking Picker

private struct FocusCustomBottomOverlay<Content: View>: View {
    var onDismiss: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.22)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            content()
                .background(
                    LinearGradient(
                        colors: [
                            Color(red: 1.00, green: 0.98, blue: 0.94),
                            Color(red: 1.00, green: 0.94, blue: 0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                        .stroke(.white.opacity(0.78), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.18), radius: 26, x: 0, y: 12)
                .padding(.horizontal, 18)
                .padding(.bottom, 10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}

private struct FocusStartBlockSheet: View {
    let hasSelection: Bool
    let selectionSummary: String
    let authorizationMessage: String?
    let accent: Color
    var chooseApps: () -> Void
    var startWithBlocking: () -> Void
    var startWithoutBlocking: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 5) {
                Text("Fokus starten")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.84))
                Text("Wähle erst, ob während dieser Session Apps gesperrt werden sollen.")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.46))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: chooseApps) {
                HStack(spacing: 12) {
                    Image(systemName: hasSelection ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(accent)
                        .frame(width: 42, height: 42)
                        .background(accent.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(hasSelection ? "App-Auswahl bearbeiten" : "Apps zum Sperren auswählen")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.8))
                        Text(selectionSummary)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.black.opacity(0.42))
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.black.opacity(0.25))
                }
                .padding(14)
                .background(.white.opacity(0.86))
                .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 19, style: .continuous)
                        .stroke(.black.opacity(0.07), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)

            if let authorizationMessage {
                Text(authorizationMessage)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.red.opacity(0.75))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                Button(action: startWithoutBlocking) {
                    Text("Ohne Sperre")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.62))
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(.white.opacity(0.86))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(.black.opacity(0.08), lineWidth: 0.5)
                        )
                }
                .buttonStyle(.plain)

                Button(action: startWithBlocking) {
                    Label(hasSelection ? "Mit Sperre" : "Auswählen", systemImage: hasSelection ? "play.fill" : "plus")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(accent)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
    }
}

private struct FocusBlockedApp: Identifiable, Hashable {
    let id: String
    let name: String
    let subtitle: String
    let icon: String
    let tint: Color

    static let presets: [FocusBlockedApp] = [
        FocusBlockedApp(id: "instagram", name: "Instagram", subtitle: "Reels und DMs", icon: "camera.fill", tint: .pink),
        FocusBlockedApp(id: "tiktok", name: "TikTok", subtitle: "Short Videos", icon: "music.note", tint: .black),
        FocusBlockedApp(id: "youtube", name: "YouTube", subtitle: "Videos und Shorts", icon: "play.rectangle.fill", tint: .red),
        FocusBlockedApp(id: "safari", name: "Safari", subtitle: "Browser-Ablenkung", icon: "safari.fill", tint: .blue),
        FocusBlockedApp(id: "messages", name: "Nachrichten", subtitle: "Chats und Gruppen", icon: "message.fill", tint: .green),
        FocusBlockedApp(id: "games", name: "Spiele", subtitle: "Gaming-Apps", icon: "gamecontroller.fill", tint: .purple)
    ]
}

private struct FocusAppBlockPickerSheet: View {
    @Binding var isEnabled: Bool
    @Binding var selectedIDs: Set<String>
    @Binding var familySelection: Any?
    let authorizationMessage: String?
    let accent: Color
    var requestScreenTimeAccess: () -> Void
    var onDone: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Button {
                        requestScreenTimeAccess()
                        isEnabled = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "hourglass.badge.plus")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(accent)
                                .frame(width: 40, height: 40)
                                .background(accent.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

                            VStack(alignment: .leading, spacing: 3) {
                                Text("Screen-Time Auswahl öffnen")
                                    .font(.system(size: 16, weight: .bold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.82))
                                Text("Wähle echte Apps und Kategorien vom iPhone aus.")
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.44))
                            }

                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.black.opacity(0.24))
                        }
                        .padding(14)
                        .background(.white.opacity(0.86))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    if let authorizationMessage {
                        Text(authorizationMessage)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.red.opacity(0.85))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    #if canImport(FamilyControls)
                    FamilyActivityPicker(selection: Binding<FamilyActivitySelection>(
                        get: { familySelection as? FamilyActivitySelection ?? FamilyActivitySelection() },
                        set: { familySelection = $0 }
                    ))
                    .frame(minHeight: 380)
                    .background(.white.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    #else
                    Toggle(isOn: $isEnabled) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Apps sperren")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                            Text("Screen-Time Auswahl ist auf diesem Gerät nicht verfügbar.")
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(accent)
                    .padding(14)
                    .background(.white.opacity(0.86))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                    Text("Fallback-Auswahl")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.38))
                        .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(spacing: 8) {
                        ForEach(FocusBlockedApp.presets) { app in
                            Button {
                                if selectedIDs.contains(app.id) {
                                    selectedIDs.remove(app.id)
                                } else {
                                    selectedIDs.insert(app.id)
                                    isEnabled = true
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(app.tint.opacity(0.12))
                                            .frame(width: 40, height: 40)
                                        Image(systemName: app.icon)
                                            .font(.system(size: 17, weight: .bold))
                                            .foregroundStyle(app.tint)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(app.name)
                                            .font(.system(size: 15, weight: .bold, design: .rounded))
                                            .foregroundStyle(.black.opacity(0.78))
                                        Text(app.subtitle)
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.black.opacity(0.42))
                                    }

                                    Spacer()

                                    Image(systemName: selectedIDs.contains(app.id) ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundStyle(selectedIDs.contains(app.id) ? accent : .black.opacity(0.22))
                                }
                                .padding(12)
                                .background(.white.opacity(0.82))
                                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    #endif

                    Text("Für echtes Sperren muss in Xcode die Screen-Time/FamilyControls-Berechtigung für die App aktiviert sein.")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                }
                .padding(16)
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 1.00, green: 0.97, blue: 0.93),
                        Color(red: 1.00, green: 0.94, blue: 0.88)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("Apps auswählen")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") {
                        if selectedIDs.isEmpty { isEnabled = false }
                        onDone()
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Settings Sheet (modernes Card‑Layout)

private struct FocusSettingsSheet: View {
    @Binding var moduleRaw: String

    @Binding var durationSummary: Int
    @Binding var durationPractice: Int
    @Binding var durationStudy: Int

    @Binding var pomodoroShortBreak: Int
    @Binding var pomodoroLongBreak: Int
    @Binding var pomodoroLongEvery: Int
    @Binding var pomodoroRounds: Int

    let accent: Color
    @Environment(\.dismiss) private var dismiss

    private var module: FocusView.FocusModule {
        FocusView.FocusModule(rawValue: moduleRaw) ?? .pomodoro
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {

                    // Modul
                    SoftCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Modul")
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundStyle(.secondary)
                            Picker("", selection: $moduleRaw) {
                                ForEach(FocusView.FocusModule.allCases) { m in
                                    Text(m.rawValue).tag(m.rawValue)
                                }
                            }
                            .pickerStyle(.segmented)
                            .tint(accent)
                        }
                    }

                    // Fokus-Dauern
                    SoftCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("Fokus‑Dauer je Modus")
                                .font(.system(size: 14, weight: .heavy, design: .rounded))
                                .foregroundStyle(.secondary)

                            SettingStepperRow(
                                title: "Zusammenfassung",
                                value: $durationSummary,
                                range: 1...180,
                                unitLabel: "Min"
                            )
                            SettingStepperRow(
                                title: "Üben",
                                value: $durationPractice,
                                range: 1...180,
                                unitLabel: "Min"
                            )
                            SettingStepperRow(
                                title: "Lernen",
                                value: $durationStudy,
                                range: 1...180,
                                unitLabel: "Min"
                            )
                        }
                    }

                    if module == .pomodoro {
                        SoftCard {
                            VStack(alignment: .leading, spacing: 14) {
                                Text("Pomodoro‑Pausen")
                                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                                    .foregroundStyle(.secondary)

                                SettingStepperRow(
                                    title: "Kurzpause",
                                    value: $pomodoroShortBreak,
                                    range: 1...60,
                                    unitLabel: "Min"
                                )
                                SettingStepperRow(
                                    title: "Lange Pause",
                                    value: $pomodoroLongBreak,
                                    range: 1...120,
                                    unitLabel: "Min"
                                )
                                SettingStepperRow(
                                    title: "Lange Pause alle",
                                    value: $pomodoroLongEvery,
                                    range: 1...10,
                                    unitLabel: "Fokus‑Phasen"
                                )
                                Divider().opacity(0.15)
                                SettingStepperRow(
                                    title: "Anzahl Pomodoro‑Runden",
                                    value: $pomodoroRounds,
                                    range: 1...12,
                                    unitLabel: "Runden"
                                )
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(
                LinearGradient(
                    colors: [
                        Color(uiColor: .systemGroupedBackground),
                        Color(uiColor: .secondarySystemGroupedBackground)
                    ],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
            )
            .navigationTitle("Fokus‑Einstellungen")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}

// Kleine, wiederverwendbare Card
private struct SoftCard<Content: View>: View {
    let content: Content
    init(@ViewBuilder _ content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .padding(16)
            .background(.white.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(.black.opacity(0.06), lineWidth: 1)
        )
            .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 8)
    }
}

// Eine moderne Stepper‑Zeile
private struct SettingStepperRow: View {
    let title: String
    @Binding var value: Int
    let range: ClosedRange<Int>
    let unitLabel: String

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(.primary)
                Text("\(value) \(unitLabel)")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Stepper("", value: $value, in: range, step: 1)
                .labelsHidden()
                .frame(width: 120)
        }
        .padding(12)
        .background(.black.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

// MARK: - kleine Hilfs‑Extension

private extension Color {
    func toHex() -> String {
        #if canImport(UIKit)
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = Int(r * 255), gi = Int(g * 255), bi = Int(b * 255)
        return String(format: "%02X%02X%02X", ri, gi, bi)
        #else
        return "FF9500"
        #endif
    }
}
