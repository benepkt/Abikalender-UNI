import SwiftUI

struct ContentView: View {
    @AppStorage("hasOnboarded") private var hasOnboarded: Bool = false
    @AppStorage("hasSeenWelcomePopup") private var hasSeenWelcomePopup: Bool = false

    // Deep-Link / Tab-Routing
    @State private var selectedTab: Int = 0 // 0=Home, 1=Stundenplan, 2=Fokus, 3=Noten
    @State private var deepLinkEventID: UUID? = nil
    @State private var schoolPath = NavigationPath()
    @State private var showStreakCelebration = false
    @State private var streakCelebrationID = UUID()
    @State private var showFocusSuccess = false
    @State private var focusSuccessMinutes = 0

    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)

    var body: some View {
        if hasOnboarded {
            MainTabView(
                selectedTab: $selectedTab,
                deepLinkEventID: $deepLinkEventID,
                schoolPath: $schoolPath
            )
            .onOpenURL(perform: handleIncomingURL(_:))
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("navigate.to.focus"))) { _ in
                selectedTab = 2
            }
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("navigate.to.school"))) { _ in
                selectedTab = 3
                schoolPath = NavigationPath()
            }
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("streak.celebration.requested"))) { _ in
                streakCelebrationID = UUID()
                withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                    showStreakCelebration = true
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: Notification.Name("focus.success.requested"))) { notification in
                focusSuccessMinutes = notification.userInfo?["minutes"] as? Int ?? 5
                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                    showFocusSuccess = true
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.9)) {
                        showFocusSuccess = false
                    }
                }
            }
            .overlay {
                if showStreakCelebration {
                    StreakCelebrationOverlay(
                        id: streakCelebrationID,
                        streak: currentStreakDaysIncludingFocusMarker,
                        weekMarks: weekLearningMarksIncludingFocusMarker(),
                        accent: accent
                    ) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.9)) {
                            showStreakCelebration = false
                        }
                    }
                    .transition(AnyTransition.opacity.combined(with: AnyTransition.scale(scale: 0.96)))
                    .zIndex(100)
                }

                if showFocusSuccess && !showStreakCelebration {
                    FocusSuccessToast(minutes: focusSuccessMinutes, accent: accent)
                        .transition(AnyTransition.move(edge: .top).combined(with: AnyTransition.opacity))
                        .zIndex(90)
                }
            }
            .fullScreenCover(isPresented: Binding(
                get: { hasOnboarded && !hasSeenWelcomePopup },
                set: { if !$0 { hasSeenWelcomePopup = true } }
            )) {
                WelcomePopupView()
            }
        } else {
            OnboardingView()
        }
    }

    private var storedLearningEvents: [LearningEvent] {
        guard let data = UserDefaults.standard.data(forKey: "learningEvents"),
              let decoded = try? JSONDecoder().decode([LearningEvent].self, from: data)
        else { return [] }
        return decoded
    }

    private var focusQualifiedDay: Date? {
        let timestamp = UserDefaults.standard.double(forKey: "focus.streak.qualifiedDay")
        guard timestamp > 0 else { return nil }
        return Calendar.current.startOfDay(for: Date(timeIntervalSince1970: timestamp))
    }

    private var currentStreakDaysIncludingFocusMarker: Int {
        let calendar = Calendar.current
        var daysSet = Set(storedLearningEvents.map { calendar.startOfDay(for: $0.date) })
        if let markerDay = focusQualifiedDay {
            daysSet.insert(markerDay)
        }

        var count = 0
        var day = calendar.startOfDay(for: Date())
        while daysSet.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    private func weekLearningMarksIncludingFocusMarker() -> [(String, Bool, Bool)] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: Date())
        let weekday = calendar.component(.weekday, from: today)
        let diff = (weekday - calendar.firstWeekday + 7) % 7
        let weekStart = calendar.date(byAdding: .day, value: -diff, to: today) ?? today
        var setDays = Set(storedLearningEvents.map { calendar.startOfDay(for: $0.date) })
        if let markerDay = focusQualifiedDay {
            setDays.insert(markerDay)
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEEE"

        return (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
            return (formatter.string(from: day).uppercased(), setDays.contains(day), calendar.isDate(day, inSameDayAs: today))
        }
    }

    private func handleIncomingURL(_ url: URL) {
        guard url.scheme?.lowercased() == "abik" else { return }

        // abik://focus
        if url.host?.lowercased() == "focus" {
            selectedTab = 2
            return
        }

        // abik://event?id=<UUID>
        if url.host?.lowercased() == "event",
           let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let idItem = comps.queryItems?.first(where: { $0.name == "id" }),
           let idString = idItem.value,
           let uuid = UUID(uuidString: idString) {
            deepLinkEventID = uuid
            selectedTab = 1
        }
    }
}

private struct FocusSuccessToast: View {
    let minutes: Int
    let accent: Color

    var body: some View {
        VStack {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(Color(red: 0.18, green: 0.74, blue: 0.45))
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Fokus gespeichert")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black.opacity(0.84))
                    Text("\(minutes) Minuten zählen jetzt für deinen Fortschritt.")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.48))
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(.white.opacity(0.65), lineWidth: 1)
            )
            .shadow(color: accent.opacity(0.18), radius: 22, x: 0, y: 10)
            .padding(.horizontal, 18)
            .padding(.top, 10)

            Spacer()
        }
    }
}

struct MainTabView: View {
    @Binding var selectedTab: Int
    @Binding var deepLinkEventID: UUID?
    @Binding var schoolPath: NavigationPath

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView()
                .tabItem {
                    Label("Übersicht", systemImage: "house")
                }
                .tag(0)

            TimetableView()
                .tabItem {
                    Label("Stundenplan", systemImage: "calendar.badge.clock")
                }
                .tag(1)

            FocusView()
                .tabItem {
                    Label("Fokus", systemImage: "timer")
                }
                .tag(2)

            SchoolHubView(path: $schoolPath)
                .tabItem {
                    Label("Noten", systemImage: "chart.bar.doc.horizontal")
                }
                .tag(3)
        }
    }
}

#Preview {
    ContentView()
}
import SwiftUI

struct WelcomePopupView: View {
    @AppStorage("hasSeenWelcomePopup") private var hasSeenWelcomePopup: Bool = false
    @Environment(\.dismiss) private var dismiss
    
    @State private var userName: String = ""
    
    let orangeGradient = LinearGradient(
        gradient: Gradient(stops: [
            .init(color: Color(red: 1, green: 0.66, blue: 0.18), location: 0.0),
            .init(color: Color(red: 1, green: 0.57, blue: 0.03), location: 0.6),
            .init(color: Color(red: 1, green: 0.80, blue: 0.48), location: 0.87)
        ]),
        startPoint: .top, endPoint: .bottom
    )
    let buttonAccent = Color(red: 1, green: 0.48, blue: 0.03)
    let headlineShadow = Color.black.opacity(0.27)
    
    var body: some View {
        ZStack {
            orangeGradient.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 0) {
                    // Top spacing
                    Color.clear.frame(height: 60)
                    
                    // Icon
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 110, height: 110)
                        Image(systemName: "graduationcap.fill")
                            .resizable().scaledToFit()
                            .frame(width: 60, height: 60)
                            .foregroundColor(.white)
                            .shadow(color: Color.orange.opacity(0.46), radius: 7, y: 2)
                    }
                    .shadow(color: .orange.opacity(0.19), radius: 10, y: 7)
                    .padding(.bottom, 32)
                    
                    // Begrüßung
                    Group {
                        Text("Herzlich willkommen")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.white)
                            .shadow(color: headlineShadow, radius: 2, y: 1)
                        
                        if !userName.isEmpty {
                            Text(userName + "!")
                                .font(.system(size: 36, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: headlineShadow, radius: 3, y: 2)
                                .padding(.top, 4)
                        }
                    }
                    .padding(.bottom, 40)
                    
                    // Infobox
                    VStack(alignment: .leading, spacing: 20) {
                        Text("🎓 AbiKalender")
                            .font(.title2.weight(.heavy))
                            .foregroundColor(.white)
                            .shadow(color: headlineShadow, radius: 2, y: 1)
                        
                        Text("Dein persönlicher Begleiter für die Abiturzeit! Behalte alle Prüfungstermine im Blick, plane deine Lernphasen individuell und bleibe motiviert auf dem Weg zum Abitur.")
                            .font(.body.weight(.medium))
                            .foregroundColor(.white.opacity(0.95))
                            .fixedSize(horizontal: false, vertical: true)
                            .lineSpacing(4)
                    }
                    .padding(24)
                    .background(
                        RoundedRectangle(cornerRadius: 20)
                            .fill(Color.white.opacity(0.15))
                            .shadow(color: Color.black.opacity(0.1), radius: 10, y: 5)
                    )
                    .padding(.horizontal, 24)
                    
                    // Erfolgs-Wunsch
                    Text("Viel Erfolg bei deinem Abitur! 🎓✨")
                        .font(.title3.weight(.bold))
                        .foregroundColor(.white)
                        .shadow(color: headlineShadow, radius: 2, y: 1)
                        .padding(.top, 24)
                        .padding(.bottom, 20)
                    
                    // Button
                    Button(action: {
                        hasSeenWelcomePopup = true
                        dismiss()
                    }) {
                        Text("Los geht's!")
                            .font(.title2).fontWeight(.heavy)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                            .background(.white)
                            .cornerRadius(32)
                            .foregroundColor(buttonAccent)
                            .shadow(color: Color.orange.opacity(0.09), radius: 3, y: 1)
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 40)
                }
            }
            .scrollIndicators(.hidden)
        }
        .preferredColorScheme(.light)
        .onAppear {
            loadUserName()
        }
    }
    
    private func loadUserName() {
        if let data = UserDefaults.standard.data(forKey: "userProfile"),
           let user = try? JSONDecoder().decode(User.self, from: data) {
            userName = user.name
        }
    }
}

#Preview {
    WelcomePopupView()
}
