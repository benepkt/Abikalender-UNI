import SwiftUI

struct OnboardingView: View {
    @AppStorage("hasOnboarded") private var hasOnboarded: Bool = false
    @AppStorage("maxExamSubjects") private var maxExamSubjects: Int = 5

    @State private var page: Int = 0
    @State private var name: String = ""
    @State private var federalState: FederalState = .hesse
    @State private var schoolLevel: SchoolLevel = .abitur
    @State private var leistungskurse: Set<Subject> = []
    @State private var pruefungsfaecher: Set<Subject> = []
    @State private var weitereFaecher: Set<Subject> = []
    @State private var pruefungsdaten: [UUID: Date] = [:]
    @State private var selectionError: String? = nil

    @State private var showingAllSubjects = false
    @State private var showingAddSubject = false
    @State private var customSubjects: [Subject] = []
    @State private var newSubjectName = ""
    @State private var newSubjectColor: Color = .orange
    @FocusState private var nameFieldFocused: Bool

    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)
    private let accentSoft = Color(red: 1.00, green: 0.72, blue: 0.20)
    private let totalPages = 7

    private var allSelectableSubjects: [Subject] {
        uniqueSubjects(showingAllSubjects ? Subject.baseSubjects + Subject.moreSubjects + customSubjects : Subject.baseSubjects + customSubjects)
    }

    var body: some View {
        ZStack {
            background

            VStack(spacing: 0) {
                topProgress

                TabView(selection: $page) {
                    welcomePage.tag(0)
                    profilePage.tag(1)
                    lkPage.tag(2)
                    examSubjectsPage.tag(3)
                    otherSubjectsPage.tag(4)
                    examDatesPage.tag(5)
                    finishPage.tag(6)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(.spring(response: 0.34, dampingFraction: 0.88), value: page)
            }

            if showingAddSubject {
                addSubjectOverlay
                    .transition(AnyTransition.opacity.combined(with: AnyTransition.scale(scale: 0.98)))
                    .zIndex(20)
            }
        }
        .preferredColorScheme(.light)
        .onAppear(perform: loadCustomSubjects)
        .onChange(of: page) { _, _ in
            nameFieldFocused = false
            selectionError = nil
        }
    }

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
                colors: [accent.opacity(0.18), .clear],
                center: .topTrailing,
                startRadius: 30,
                endRadius: 420
            )
            .ignoresSafeArea()
        )
    }

    private var topProgress: some View {
        VStack(spacing: 12) {
            HStack(spacing: 5) {
                ForEach(0..<totalPages, id: \.self) { index in
                    Capsule()
                        .fill(index <= page ? accent : .black.opacity(0.08))
                        .frame(height: 5)
                        .animation(.easeOut(duration: 0.2), value: page)
                }
            }
            .padding(.horizontal, 24)

            HStack {
                Text(page == 0 ? "ABI KALENDER" : "SCHRITT \(page) VON \(totalPages - 1)")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.38))
                    .tracking(0.6)
                Spacer()
                if page > 0 {
                    Button {
                        withAnimation { page = max(0, page - 1) }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .heavy))
                            .foregroundStyle(.black.opacity(0.48))
                            .frame(width: 34, height: 34)
                            .background(.white.opacity(0.72))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
        }
        .padding(.top, 16)
    }

    private var welcomePage: some View {
        OnboardingPageShell {
            VStack(spacing: 20) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.72))
                        .frame(width: 132, height: 132)
                    Image(systemName: "graduationcap.fill")
                        .font(.system(size: 58, weight: .bold))
                        .foregroundStyle(accent)
                }
                .shadow(color: accent.opacity(0.16), radius: 24, y: 12)

                VStack(spacing: 8) {
                    Text("Willkommen bei AbiKalender")
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black.opacity(0.86))
                        .multilineTextAlignment(.center)
                    Text("Richte Profil, Fächer und Prüfungen einmal ein. Danach gehört die App dir.")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.48))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: 10) {
                    introRow(icon: "calendar.badge.clock", title: "Prüfungen im Blick")
                    introRow(icon: "chart.line.uptrend.xyaxis", title: "Noten & Fortschritt")
                    introRow(icon: "timer", title: "Fokus ohne Ablenkung")
                }
            }
        } footer: {
            primaryButton("Los geht's", enabled: true) { nextStep() }
        }
    }

    private var profilePage: some View {
        OnboardingPageShell(title: "Wer bist du?", subtitle: "Gib kurz an, wie AbiKalender zu dir passen soll.") {
            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.76))
                        .frame(width: 94, height: 94)
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 54, weight: .bold))
                        .foregroundStyle(accent)
                }
                .shadow(color: accent.opacity(0.14), radius: 18, y: 8)

                TextField("Dein Name", text: $name)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .padding(.horizontal, 18)
                    .frame(height: 56)
                    .background(.white.opacity(0.86))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(.black.opacity(0.07), lineWidth: 0.5))
                    .focused($nameFieldFocused)

                Menu {
                    ForEach(FederalState.allCases) { state in
                        Button(state.displayName) { federalState = state }
                    }
                } label: {
                    compactInfoCard(title: "Bundesland", value: federalState.displayName)
                }
                .buttonStyle(.plain)

                schoolLevelPicker
            }
        } footer: {
            primaryButton("Weiter", enabled: !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) { nextStep() }
        }
    }

    private var lkPage: some View {
        subjectPage(
            title: "Deine Leistungskurse",
            subtitle: "Wähle bis zu zwei LKs aus. Du kannst Fächer ergänzen.",
            selected: leistungskurse,
            maxSelection: 2,
            canContinue: uniqueSubjectCount(leistungskurse) == 2,
            buttonTitle: "Weiter",
            onSubjectTap: toggleLK,
            onContinue: {
                pruefungsfaecher.formUnion(leistungskurse)
                nextStep()
            }
        )
    }

    private var examSubjectsPage: some View {
        subjectPage(
            title: "Prüfungsfächer",
            subtitle: "Wähle deine Abiturprüfungsfächer. Deine LKs sind gesetzt.",
            selected: pruefungsfaecher,
            maxSelection: maxExamSubjects,
            canContinue: uniqueSubjectCount(pruefungsfaecher) == maxExamSubjects,
            buttonTitle: "Weiter",
            onSubjectTap: togglePF,
            onContinue: {
                maxExamSubjects = max(1, uniqueSubjectCount(pruefungsfaecher))
                nextStep()
            },
            showExamCountControl: true
        )
    }

    private var otherSubjectsPage: some View {
        subjectPage(
            title: "Weitere Fächer",
            subtitle: "Optional: Fächer, die du außerdem im Stundenplan oder bei Noten brauchst.",
            selected: weitereFaecher,
            maxSelection: 18,
            canContinue: true,
            buttonTitle: "Weiter",
            onSubjectTap: toggleWeitereFaecher,
            onContinue: nextStep,
            secondaryTitle: "Überspringen"
        )
    }

    private var examDatesPage: some View {
        OnboardingPageShell(title: "Prüfungstermine", subtitle: "Optional: Lege Termine direkt fest. Du kannst sie später ändern.") {
            VStack(spacing: 10) {
                if pruefungsfaecher.isEmpty {
                    emptyHint("Noch keine Prüfungsfächer ausgewählt.")
                } else {
                    ForEach(uniqueSubjects(Array(pruefungsfaecher)).sorted { $0.name < $1.name }, id: \.id) { subject in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(subject.color.color)
                                .frame(width: 10, height: 10)
                            Text(subject.name)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                                .foregroundStyle(.black.opacity(0.78))
                            Spacer()
                            DatePicker(
                                "",
                                selection: Binding(
                                    get: { pruefungsdaten[subject.id] ?? Date() },
                                    set: { pruefungsdaten[subject.id] = $0 }
                                ),
                                displayedComponents: [.date]
                            )
                            .labelsHidden()
                            .environment(\.locale, Locale(identifier: "de_DE"))
                        }
                        .padding(14)
                        .background(.white.opacity(0.78))
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
            }
        } footer: {
            VStack(spacing: 10) {
                primaryButton("Weiter", enabled: true) { nextStep() }
                secondaryButton("Überspringen") { nextStep() }
            }
        }
    }

    private var finishPage: some View {
        OnboardingPageShell {
            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.76))
                        .frame(width: 108, height: 108)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 52, weight: .bold))
                        .foregroundStyle(accent)
                }
                .shadow(color: .black.opacity(0.08), radius: 18, y: 9)

                VStack(spacing: 8) {
                    Text("Alles bereit")
                        .font(.system(size: 32, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black.opacity(0.86))
                    Text("Dein AbiKalender ist eingerichtet. Viel Erfolg bei deinem Abitur!")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.48))
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    summaryTile(value: "\(uniqueSubjects(Array(pruefungsfaecher) + Array(weitereFaecher)).count)", label: "Fächer")
                    summaryTile(value: "\(uniqueSubjectCount(pruefungsfaecher))", label: "Prüfungen")
                    summaryTile(value: schoolLevel.rawValue, label: "Bereich")
                }
            }
        } footer: {
            primaryButton("Starten", enabled: true) {
                saveUser()
                saveLeistungskurse()
                hasOnboarded = true
            }
        }
    }

    private func subjectPage(
        title: String,
        subtitle: String,
        selected: Set<Subject>,
        maxSelection: Int,
        canContinue: Bool,
        buttonTitle: String,
        onSubjectTap: @escaping (Subject) -> Void,
        onContinue: @escaping () -> Void,
        secondaryTitle: String? = nil,
        showExamCountControl: Bool = false
    ) -> some View {
        OnboardingPageShell(title: title, subtitle: subtitle) {
            VStack(spacing: 12) {
                HStack {
                    Text("\(uniqueSubjectCount(selected))/\(maxSelection) ausgewählt")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(accent)
                    Spacer()
                    Button(showingAllSubjects ? "Kürzer" : "Mehr Fächer") {
                        withAnimation { showingAllSubjects.toggle() }
                    }
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.45))
                }

                if showExamCountControl {
                    examCountControl
                }

                if let selectionError {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(selectionError)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(accent)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(accent.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                }

                ScrollView(.vertical, showsIndicators: false) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        ForEach(allSelectableSubjects) { subject in
                            let isSelected = containsSubject(subject, in: selected)
                            subjectChip(subject, selected: isSelected, disabled: !isSelected && uniqueSubjectCount(selected) >= maxSelection) {
                                onSubjectTap(subject)
                            }
                        }
                        addSubjectChip
                    }
                    .padding(.bottom, 4)
                }
                .frame(maxHeight: 380)
            }
        } footer: {
            VStack(spacing: 10) {
                primaryButton(buttonTitle, enabled: canContinue, action: onContinue)
                if let secondaryTitle {
                    secondaryButton(secondaryTitle, action: onContinue)
                }
            }
        }
    }

    private func introRow(icon: String, title: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 38, height: 38)
                .background(accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.74))
            Spacer()
        }
        .padding(12)
        .background(.white.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func subjectChip(_ subject: Subject, selected: Bool, disabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Circle()
                    .fill(selected ? .white : subject.color.color)
                    .frame(width: 11, height: 11)
                Text(subject.name)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(disabled ? .black.opacity(0.28) : selected ? .white : .black.opacity(0.74))
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(accent)
                        .frame(width: 20, height: 20)
                        .background(.white)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 11)
            .frame(height: 44)
            .background(selected ? accent : .white.opacity(0.76))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(selected ? .white.opacity(0.9) : .black.opacity(0.06), lineWidth: selected ? 1.4 : 0.8)
            )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    private var examCountControl: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Anzahl Prüfungsfächer")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.72))
                Text("Normal sind 5, bei Bedarf kannst du mehr wählen.")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }
            Spacer()
            Button {
                maxExamSubjects = max(3, maxExamSubjects - 1)
                trimExamSubjectsIfNeeded()
            } label: {
                Image(systemName: "minus")
                    .font(.system(size: 13, weight: .heavy))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)

            Text("\(maxExamSubjects)")
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(accent)
                .monospacedDigit()
                .frame(width: 28)

            Button {
                maxExamSubjects = min(8, maxExamSubjects + 1)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .heavy))
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(.white.opacity(0.76))
        .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
    }

    private var schoolLevelPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Wofür nutzt du AbiKalender?")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.72))

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                ForEach(SchoolLevel.allCases) { level in
                    Button {
                        schoolLevel = level
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: schoolLevel == level ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 14, weight: .bold))
                            Text(level.rawValue)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                            Spacer(minLength: 0)
                        }
                        .foregroundStyle(schoolLevel == level ? .white : .black.opacity(0.65))
                        .padding(.horizontal, 12)
                        .frame(height: 42)
                        .background(schoolLevel == level ? accent : .white.opacity(0.74))
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(14)
        .background(.white.opacity(0.52))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var addSubjectChip: some View {
        Button {
            showingAddSubject = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.system(size: 13, weight: .heavy))
                Text("Eigenes Fach")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Spacer()
            }
            .foregroundStyle(accent)
            .padding(.horizontal, 11)
            .frame(height: 44)
            .background(.white.opacity(0.52))
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).stroke(accent.opacity(0.28), lineWidth: 0.8))
        }
        .buttonStyle(.plain)
    }

    private func compactInfoCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.38))
            Text(value)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.78))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.white.opacity(0.78))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func summaryTile(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.68)
            Text(label)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.black.opacity(0.42))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(.white.opacity(0.76))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func emptyHint(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(.black.opacity(0.45))
            .frame(maxWidth: .infinity)
            .padding(18)
            .background(.white.opacity(0.72))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func primaryButton(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(title)
                Image(systemName: page == totalPages - 1 ? "checkmark" : "arrow.right")
            }
            .font(.system(size: 17, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(enabled ? accent : .black.opacity(0.18))
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(accent)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(.white.opacity(0.64))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var addSubjectOverlay: some View {
        ZStack {
            Color.black.opacity(0.22)
                .ignoresSafeArea()
                .onTapGesture { showingAddSubject = false }

            VStack(spacing: 16) {
                Text("Eigenes Fach")
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.84))

                TextField("Fachname", text: $newSubjectName)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .padding(.horizontal, 16)
                    .frame(height: 54)
                    .background(.white.opacity(0.86))
                    .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))

                ColorPicker("Farbe", selection: $newSubjectColor)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .padding(14)
                    .background(.white.opacity(0.72))
                    .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))

                HStack(spacing: 10) {
                    secondaryButton("Abbrechen") {
                        showingAddSubject = false
                        newSubjectName = ""
                    }
                    primaryButton("Hinzufügen", enabled: !newSubjectName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                        addCustomSubject()
                    }
                }
            }
            .padding(20)
            .background(
                LinearGradient(
                    colors: [Color(red: 1.00, green: 0.98, blue: 0.94), Color(red: 1.00, green: 0.94, blue: 0.88)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 22)
        }
    }

    private func nextStep() {
        nameFieldFocused = false
        withAnimation { page = min(page + 1, totalPages - 1) }
    }

    private func showSelectionError(_ text: String) {
        withAnimation(.easeOut(duration: 0.18)) {
            selectionError = text
        }
    }

    private func toggleLK(_ subject: Subject) {
        selectionError = nil
        if containsSubject(subject, in: leistungskurse) {
            removeSubject(subject, from: &leistungskurse)
            removeSubject(subject, from: &pruefungsfaecher)
        } else if uniqueSubjectCount(leistungskurse) < 2 {
            leistungskurse.insert(subject)
        } else {
            showSelectionError("Du kannst maximal zwei Leistungskurse auswählen.")
        }
    }

    private func togglePF(_ subject: Subject) {
        selectionError = nil
        if containsSubject(subject, in: leistungskurse), containsSubject(subject, in: pruefungsfaecher) {
            showSelectionError("Leistungskurse sind automatisch Prüfungsfächer und bleiben hier gesetzt.")
            return
        }
        if containsSubject(subject, in: pruefungsfaecher) {
            removeSubject(subject, from: &pruefungsfaecher)
        } else if uniqueSubjectCount(pruefungsfaecher) < maxExamSubjects {
            pruefungsfaecher.insert(subject)
        } else {
            showSelectionError("Du hast bereits \(maxExamSubjects) Prüfungsfächer ausgewählt.")
        }
    }

    private func toggleWeitereFaecher(_ subject: Subject) {
        selectionError = nil
        if containsSubject(subject, in: weitereFaecher) {
            removeSubject(subject, from: &weitereFaecher)
        } else if containsSubject(subject, in: leistungskurse) {
            showSelectionError("\(subject.name) ist schon als Leistungskurs gespeichert.")
        } else if containsSubject(subject, in: pruefungsfaecher) {
            showSelectionError("\(subject.name) ist schon als Prüfungsfach gespeichert.")
        } else {
            weitereFaecher.insert(subject)
        }
    }

    private func normalizedSubjectName(_ subject: Subject) -> String {
        subject.name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func uniqueSubjects(_ subjects: [Subject]) -> [Subject] {
        var seen: Set<String> = []
        var result: [Subject] = []
        for subject in subjects {
            let key = normalizedSubjectName(subject)
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            result.append(subject)
        }
        return result
    }

    private func uniqueSubjectCount(_ subjects: Set<Subject>) -> Int {
        Set(subjects.map(normalizedSubjectName)).count
    }

    private func containsSubject(_ subject: Subject, in subjects: Set<Subject>) -> Bool {
        let key = normalizedSubjectName(subject)
        return subjects.contains { $0.id == subject.id || normalizedSubjectName($0) == key }
    }

    private func removeSubject(_ subject: Subject, from subjects: inout Set<Subject>) {
        let key = normalizedSubjectName(subject)
        subjects = subjects.filter { $0.id != subject.id && normalizedSubjectName($0) != key }
    }

    private func trimExamSubjectsIfNeeded() {
        while uniqueSubjectCount(pruefungsfaecher) > maxExamSubjects, let last = pruefungsfaecher.sorted(by: { $0.name > $1.name }).first {
            removeSubject(last, from: &pruefungsfaecher)
        }
    }

    private func saveUser() {
        let pfArray = uniqueSubjects(Array(pruefungsfaecher))
        let weitereArray = uniqueSubjects(Array(weitereFaecher))
        let allUserSubjects = uniqueSubjects(pfArray + weitereArray)

        let finalSubjects = allUserSubjects.map { subject -> Subject in
            var edited = subject
            edited.isLK = containsSubject(subject, in: leistungskurse)
            return edited
        }

        let user = User(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            state: federalState,
            schoolLevel: schoolLevel,
            subjects: finalSubjects,
            learningGoal: schoolLevel.rawValue
        )
        if let data = try? JSONEncoder().encode(user) {
            UserDefaults.standard.set(data, forKey: "userProfile")
        }

        let dataManager = SchoolDataManager.shared
        dataManager.abiExams.removeAll()
        for subject in pfArray {
            dataManager.abiExams.append(AbiExamEntry(subjectId: subject.id, points: 0, multiplier: 4))
        }
        dataManager.saveAbiExams()

        let examDates = Dictionary(uniqueKeysWithValues: pruefungsdaten.map { ($0.key.uuidString, $0.value.timeIntervalSince1970) })
        UserDefaults.standard.set(examDates, forKey: "examDates")
    }

    private func saveLeistungskurse() {
        UserDefaults.standard.set(leistungskurse.map { $0.id.uuidString }, forKey: "leistungskurse")
    }

    private func addCustomSubject() {
        let trimmed = newSubjectName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let new = Subject(name: trimmed, color: ColorData(color: newSubjectColor))
        customSubjects.append(new)
        persistCustomSubjects()
        newSubjectName = ""
        newSubjectColor = .orange
        showingAddSubject = false
    }

    private func loadCustomSubjects() {
        if let data = UserDefaults.standard.data(forKey: "customSubjects"),
           let decoded = try? JSONDecoder().decode([Subject].self, from: data) {
            customSubjects = decoded
        }
    }

    private func persistCustomSubjects() {
        if let data = try? JSONEncoder().encode(customSubjects) {
            UserDefaults.standard.set(data, forKey: "customSubjects")
        }
    }
}

private struct OnboardingPageShell<Content: View, Footer: View>: View {
    var title: String?
    var subtitle: String?
    @ViewBuilder var content: () -> Content
    @ViewBuilder var footer: () -> Footer

    init(title: String? = nil, subtitle: String? = nil, @ViewBuilder content: @escaping () -> Content, @ViewBuilder footer: @escaping () -> Footer) {
        self.title = title
        self.subtitle = subtitle
        self.content = content
        self.footer = footer
    }

    var body: some View {
        VStack(spacing: 18) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    if let title {
                        VStack(spacing: 6) {
                            Text(title)
                                .font(.system(size: 30, weight: .heavy, design: .rounded))
                                .foregroundStyle(.black.opacity(0.86))
                                .multilineTextAlignment(.center)
                            if let subtitle {
                                Text(subtitle)
                                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.black.opacity(0.46))
                                    .multilineTextAlignment(.center)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.top, 8)
                    }

                    content()
                }
                .padding(18)
                .frame(maxWidth: .infinity)
                .background(.white.opacity(0.46))
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(.white.opacity(0.72), lineWidth: 1))
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 12)
            }

            footer()
                .padding(.horizontal, 18)
                .padding(.bottom, 20)
        }
    }
}

extension Subject {
    static var baseSubjects: [Subject] {
        [
            .init(name: "Deutsch", color: .init(color: .red)),
            .init(name: "Englisch", color: .init(color: .blue)),
            .init(name: "Mathematik", color: .init(color: .green)),
            .init(name: "Biologie", color: .init(color: .purple)),
            .init(name: "Geschichte", color: .init(color: .orange)),
            .init(name: "Physik", color: .init(color: .cyan)),
            .init(name: "Chemie", color: .init(color: .yellow)),
            .init(name: "Kunst", color: .init(color: .pink)),
            .init(name: "Politik & Wirtschaft", color: .init(color: .teal)),
            .init(name: "Musik", color: .init(color: .mint)),
            .init(name: "Informatik", color: .init(color: .gray)),
            .init(name: "Erdkunde", color: .init(color: .brown))
        ]
    }

    static var moreSubjects: [Subject] {
        [
            .init(name: "Französisch", color: .init(color: .mint)),
            .init(name: "Spanisch", color: .init(color: .teal)),
            .init(name: "Latein", color: .init(color: .purple)),
            .init(name: "Philosophie", color: .init(color: .indigo)),
            .init(name: "Ethik", color: .init(color: .yellow)),
            .init(name: "Religion", color: .init(color: .yellow)),
            .init(name: "Sport", color: .init(color: .green)),
            .init(name: "Darstellendes Spiel", color: .init(color: .pink)),
            .init(name: "Wirtschaft", color: .init(color: .teal)),
            .init(name: "Psychologie", color: .init(color: .purple))
        ]
    }
}

#Preview {
    OnboardingView()
}
