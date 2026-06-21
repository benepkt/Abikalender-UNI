import SwiftUI

private struct SubjectPreset: Identifiable {
    var id: String { name }
    let name: String
    let icon: String
    let color: Color
}

struct EditSubjectsView: View {
    @ObservedObject private var dataManager = SchoolDataManager.shared
    @Environment(\.dismiss) private var dismiss

    @State private var editorSubject: Subject? = nil
    @State private var editorName: String = ""
    @State private var editorColor: Color = .blue
    @State private var editorIsLK: Bool = false
    @State private var editorIconName: String = "book.closed.fill"
    @State private var editorNotes: String = ""
    @State private var editorRoom: String = ""
    @State private var editorTeacher: String = ""
    @State private var showEditor = false
    @State private var showAddChoice = false
    @State private var showPresetPicker = false
    @State private var selectedPresetIds: Set<String> = []

    private let accent = Color(red: 1.00, green: 0.48, blue: 0.03)
    private let defaultSubjectIcon = "book.closed.fill"
    private let subjectIcons = [
        "book.closed.fill", "function", "textformat.abc", "globe.europe.africa.fill",
        "atom", "flask.fill", "sum", "paintpalette.fill",
        "music.note", "figure.run", "laptopcomputer", "brain.head.profile"
    ]
    private let subjectColors: [Color] = [
        Color(red: 0.10, green: 0.52, blue: 0.96),
        Color(red: 0.18, green: 0.74, blue: 0.45),
        Color(red: 1.00, green: 0.48, blue: 0.03),
        Color(red: 0.62, green: 0.34, blue: 0.96),
        Color(red: 0.94, green: 0.24, blue: 0.35),
        Color(red: 0.95, green: 0.72, blue: 0.18)
    ]
    private let schoolSubjectPresets: [SubjectPreset] = [
        SubjectPreset(name: "Deutsch", icon: "textformat.abc", color: Color(red: 0.10, green: 0.52, blue: 0.96)),
        SubjectPreset(name: "Mathematik", icon: "function", color: Color(red: 0.62, green: 0.34, blue: 0.96)),
        SubjectPreset(name: "Englisch", icon: "globe.europe.africa.fill", color: Color(red: 0.18, green: 0.74, blue: 0.45)),
        SubjectPreset(name: "Geschichte", icon: "building.columns.fill", color: Color(red: 0.67, green: 0.44, blue: 0.22)),
        SubjectPreset(name: "Politik & Wirtschaft", icon: "newspaper.fill", color: Color(red: 0.25, green: 0.34, blue: 0.70)),
        SubjectPreset(name: "Biologie", icon: "leaf.fill", color: Color(red: 0.16, green: 0.62, blue: 0.36)),
        SubjectPreset(name: "Chemie", icon: "flask.fill", color: Color(red: 0.00, green: 0.60, blue: 0.70)),
        SubjectPreset(name: "Physik", icon: "atom", color: Color(red: 0.25, green: 0.48, blue: 0.95)),
        SubjectPreset(name: "Erdkunde", icon: "map.fill", color: Color(red: 0.14, green: 0.55, blue: 0.50)),
        SubjectPreset(name: "Informatik", icon: "laptopcomputer", color: Color(red: 0.20, green: 0.22, blue: 0.28)),
        SubjectPreset(name: "Kunst", icon: "paintpalette.fill", color: Color(red: 0.94, green: 0.24, blue: 0.35)),
        SubjectPreset(name: "Musik", icon: "music.note", color: Color(red: 0.72, green: 0.34, blue: 0.86)),
        SubjectPreset(name: "Sport", icon: "figure.run", color: Color(red: 1.00, green: 0.48, blue: 0.03)),
        SubjectPreset(name: "Religion / Ethik", icon: "heart.text.square.fill", color: Color(red: 0.95, green: 0.72, blue: 0.18)),
        SubjectPreset(name: "Französisch", icon: "flag.fill", color: Color(red: 0.10, green: 0.35, blue: 0.88)),
        SubjectPreset(name: "Spanisch", icon: "sun.max.fill", color: Color(red: 0.96, green: 0.56, blue: 0.12)),
        SubjectPreset(name: "Latein", icon: "scroll.fill", color: Color(red: 0.55, green: 0.38, blue: 0.23))
    ]

    var body: some View {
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

            if showEditor {
                subjectEditorScreen
            } else if showPresetPicker {
                presetPickerScreen
            } else if showAddChoice {
                addChoiceScreen
            } else {
                subjectListScreen
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.light)
    }

    private var subjectListScreen: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                header
                infoCard
                subjectsContent
                Spacer(minLength: 34)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.9))
                        .frame(width: 40, height: 40)
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(accent)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text("Fächer bearbeiten")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.9))
                Text("\(dataManager.userSubjects.count) Fächer")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }

            Spacer()

            Button {
                openAddChoice()
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(accent)
                        .frame(width: 44, height: 40)
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var infoCard: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accent.opacity(0.13))
                    .frame(width: 40, height: 40)
                Image(systemName: "books.vertical.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(accent)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text("Hier kannst du neue Fächer erstellen oder bestehende Fächer bearbeiten.")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)

                Text("Tippe auf +, um ein Fach aus Vorlagen auszuwählen oder ein eigenes Fach zu erstellen.")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.45))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }

    private var addChoiceScreen: some View {
        VStack(spacing: 0) {
            simpleHeader(title: "Fach hinzufügen", subtitle: "Wie möchtest du starten?") {
                closeAddChoice()
            }

            VStack(spacing: 14) {
                choiceCard(
                    icon: "square.grid.2x2.fill",
                    color: accent,
                    title: "Aus Vorlagen auswählen",
                    subtitle: "Deutsch, Mathe, Englisch, Biologie und weitere Schulfächer schnell hinzufügen."
                ) {
                    openPresetPicker()
                }

                choiceCard(
                    icon: "pencil.and.scribble",
                    color: Color(red: 0.10, green: 0.52, blue: 0.96),
                    title: "Eigenes Fach erstellen",
                    subtitle: "Name, Symbol, Raum, Lehrer, Notizen und LK-Status selbst festlegen."
                ) {
                    openEditor()
                }

                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
        .navigationBarBackButtonHidden(true)
        .navigationBarHidden(true)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var presetPickerScreen: some View {
        VStack(spacing: 0) {
            simpleHeader(title: "Vorlagen", subtitle: "Wähle passende Schulfächer aus.") {
                closePresetPicker()
            }

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    let presets = availablePresetSubjects

                    if presets.isEmpty {
                        emptyPresetState
                    } else {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(presets) { preset in
                                Button {
                                    togglePresetSelection(preset)
                                } label: {
                                    let isSelected = selectedPresetIds.contains(preset.id)

                                    HStack(spacing: 10) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(preset.color.opacity(isSelected ? 0.22 : 0.14))
                                                .frame(width: 34, height: 34)
                                            Image(systemName: isSelected ? "checkmark" : preset.icon)
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(preset.color)
                                        }

                                        Text(preset.name)
                                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.black.opacity(0.82))
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.75)

                                        Spacer(minLength: 0)
                                    }
                                    .padding(10)
                                    .background(isSelected ? preset.color.opacity(0.12) : .white.opacity(0.92))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(isSelected ? preset.color.opacity(0.55) : .clear, lineWidth: 2)
                                    )
                                    .shadow(color: .black.opacity(0.035), radius: 8, x: 0, y: 4)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Spacer(minLength: 34)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
            }

            presetBottomBar
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    private var presetBottomBar: some View {
        HStack(spacing: 12) {
            Button {
                closePresetPicker()
            } label: {
                Text("Zurück")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.55))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.white.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                addSelectedPresetSubjects()
            } label: {
                Text(selectedPresetIds.isEmpty ? "Auswahl hinzufügen" : "\(selectedPresetIds.count) hinzufügen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(selectedPresetIds.isEmpty)
            .opacity(selectedPresetIds.isEmpty ? 0.55 : 1)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(.white.opacity(0.74))
    }

    @ViewBuilder
    private var emptyPresetState: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(accent)
            Text("Alle Vorlagen hinzugefügt")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.88))
            Text("Du kannst trotzdem jederzeit ein eigenes Fach erstellen.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.black.opacity(0.48))
                .multilineTextAlignment(.center)

            Button {
                openEditor()
            } label: {
                Text("Eigenes Fach erstellen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }

    private func choiceCard(
        icon: String,
        color: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(color.opacity(0.14))
                        .frame(width: 46, height: 46)
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(color)
                }

                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundStyle(.black.opacity(0.88))
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundStyle(.black.opacity(0.48))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black.opacity(0.25))
                    .padding(.top, 15)
            }
            .padding(16)
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
    }

    private func simpleHeader(title: String, subtitle: String, backAction: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Button(action: backAction) {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.9))
                        .frame(width: 40, height: 40)
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(accent)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.9))
                Text(subtitle)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }

            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var subjectsContent: some View {
        if dataManager.userSubjects.isEmpty {
            emptyState
        } else {
            VStack(spacing: 10) {
                ForEach(dataManager.userSubjects) { subject in
                    subjectRow(subject)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(accent.opacity(0.12))
                    .frame(width: 64, height: 64)
                Image(systemName: "plus.square.on.square")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(accent)
            }

            VStack(spacing: 5) {
                Text("Noch keine Fächer")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.88))

                Text("Erstelle dein erstes Fach. Danach kannst du es im Profil als Prüfungsfach auswählen und einen Prüfungstermin setzen.")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.48))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button {
                openAddChoice()
            } label: {
                Text("Erstes Fach erstellen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(20)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }

    private func subjectRow(_ subject: Subject) -> some View {
        Button {
            openEditor(for: subject)
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(subject.color.color.opacity(0.16))
                        .frame(width: 42, height: 42)
                    Image(systemName: subject.iconName ?? defaultSubjectIcon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(subject.color.color)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(subject.name)
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.86))

                    Text(subjectSubtitle(subject))
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.black.opacity(0.42))
                }

                Spacer()

                if subject.isLK == true {
                    Text("LK")
                        .font(.system(size: 12, weight: .heavy, design: .rounded))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(accent.opacity(0.12))
                        .clipShape(Capsule())
                }

                Image(systemName: "pencil")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.black.opacity(0.25))
            }
            .padding(15)
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.035), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
    }

    private var subjectEditorScreen: some View {
        VStack(spacing: 0) {
            editorHeader

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    editorPreviewCard
                    subjectNameField
                    iconPicker
                    colorPicker
                    detailsFields
                    notesField
                    lkToggle

                    if editorSubject != nil {
                        deleteButton
                    }

                    Spacer(minLength: 28)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
            }

            editorBottomBar
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    private var editorHeader: some View {
        HStack(spacing: 12) {
            Button {
                closeEditor()
            } label: {
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.9))
                        .frame(width: 40, height: 40)
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(accent)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(editorSubject == nil ? "Neues Fach" : "Fach bearbeiten")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.9))
                Text("Details für Unterricht und Planung")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.42))
            }

            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 10)
    }

    private var editorPreviewCard: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(editorColor.opacity(0.14))
                    .frame(width: 54, height: 54)
                Image(systemName: editorIconName)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(editorColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(trimmedEditorName.isEmpty ? "Fachname" : trimmedEditorName)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .foregroundStyle(.black.opacity(0.88))
                Text("Symbol, Farbe, Raum, Lehrer und Notizen")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundStyle(.black.opacity(0.45))
            }

            Spacer()
        }
        .padding(16)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, x: 0, y: 6)
    }

    private var subjectNameField: some View {
        TextField("Fachname", text: $editorName)
            .textInputAutocapitalization(.words)
            .disableAutocorrection(true)
            .font(.system(size: 18, weight: .semibold, design: .rounded))
            .padding(.horizontal, 14)
            .frame(height: 52)
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.035), radius: 10, x: 0, y: 5)
    }

    private var iconPicker: some View {
        editorSection(title: "Symbol") {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 6), spacing: 8) {
                ForEach(subjectIcons, id: \.self) { icon in
                    Button {
                        editorIconName = icon
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(editorIconName == icon ? editorColor.opacity(0.16) : Color.black.opacity(0.045))
                                .frame(height: 42)
                            Image(systemName: icon)
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(editorIconName == icon ? editorColor : .black.opacity(0.45))
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var colorPicker: some View {
        editorSection(title: "Farbe") {
            HStack(spacing: 10) {
                ForEach(Array(subjectColors.enumerated()), id: \.offset) { _, color in
                    Button {
                        editorColor = color
                    } label: {
                        Circle()
                            .fill(color)
                            .frame(width: 34, height: 34)
                            .overlay(
                                Circle()
                                    .stroke(.black.opacity(colorsMatch(editorColor, color) ? 0.28 : 0), lineWidth: 3)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var detailsFields: some View {
        VStack(spacing: 10) {
            detailTextField(icon: "door.left.hand.open", placeholder: "Raum (optional)", text: $editorRoom)
            detailTextField(icon: "person.fill", placeholder: "Lehrer (optional)", text: $editorTeacher)
        }
    }

    private var notesField: some View {
        editorSection(title: "Notizen") {
            TextEditor(text: $editorNotes)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .frame(minHeight: 110)
                .padding(10)
                .scrollContentBackground(.hidden)
                .background(Color.black.opacity(0.045))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private var lkToggle: some View {
        Button {
            editorIsLK.toggle()
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill((editorIsLK ? accent : Color.gray).opacity(0.13))
                        .frame(width: 36, height: 36)
                    Image(systemName: editorIsLK ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(editorIsLK ? accent : .gray)
                }
                Text("Leistungskurs (LK)")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.84))
                Spacer()
            }
            .padding(14)
            .background(.white.opacity(0.92))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.035), radius: 10, x: 0, y: 5)
        }
        .buttonStyle(.plain)
    }

    private var deleteButton: some View {
        Button {
            deleteCurrentSubject()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "trash.fill")
                    .font(.system(size: 16, weight: .bold))
                Text("Fach löschen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                Spacer()
            }
            .foregroundStyle(.red)
            .padding(14)
            .background(Color.red.opacity(0.09))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var editorBottomBar: some View {
        HStack(spacing: 12) {
            Button {
                closeEditor()
            } label: {
                Text("Abbrechen")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.black.opacity(0.55))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.white.opacity(0.92))
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                saveSubject()
            } label: {
                Text("Speichern")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(trimmedEditorName.isEmpty)
            .opacity(trimmedEditorName.isEmpty ? 0.55 : 1)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 18)
        .background(.white.opacity(0.74))
    }

    private var trimmedEditorName: String {
        editorName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var availablePresetSubjects: [SubjectPreset] {
        let existingNames = Set(dataManager.userSubjects.map { normalizedSubjectName($0.name) })
        return schoolSubjectPresets.filter { !existingNames.contains(normalizedSubjectName($0.name)) }
    }

    private func openAddChoice() {
        withAnimation(.easeOut(duration: 0.18)) {
            showAddChoice = true
            showPresetPicker = false
            showEditor = false
        }
    }

    private func closeAddChoice() {
        withAnimation(.easeOut(duration: 0.18)) {
            showAddChoice = false
        }
    }

    private func openPresetPicker() {
        withAnimation(.easeOut(duration: 0.18)) {
            selectedPresetIds = []
            showPresetPicker = true
            showAddChoice = false
            showEditor = false
        }
    }

    private func closePresetPicker() {
        withAnimation(.easeOut(duration: 0.18)) {
            showPresetPicker = false
            showAddChoice = true
        }
    }

    private func openEditor(for subject: Subject? = nil) {
        editorSubject = subject
        editorName = subject?.name ?? ""
        editorColor = subject?.color.color ?? subjectColors[0]
        editorIsLK = subject?.isLK ?? false
        editorIconName = subject?.iconName ?? defaultSubjectIcon
        editorNotes = subject?.notes ?? ""
        editorRoom = subject?.room ?? ""
        editorTeacher = subject?.teacher ?? ""

        withAnimation(.easeOut(duration: 0.18)) {
            showEditor = true
            showAddChoice = false
            showPresetPicker = false
        }
    }

    private func addPresetSubject(_ preset: SubjectPreset) {
        let subject = Subject(
            name: preset.name,
            color: ColorData(color: preset.color),
            isLK: false,
            iconName: preset.icon,
            notes: nil,
            room: nil,
            teacher: nil
        )
        dataManager.userSubjects.append(subject)
        dataManager.saveUserSubjects()
    }

    private func togglePresetSelection(_ preset: SubjectPreset) {
        if selectedPresetIds.contains(preset.id) {
            selectedPresetIds.remove(preset.id)
        } else {
            selectedPresetIds.insert(preset.id)
        }
    }

    private func addSelectedPresetSubjects() {
        let selected = availablePresetSubjects.filter { selectedPresetIds.contains($0.id) }
        selected.forEach { addPresetSubject($0) }
        selectedPresetIds = []

        withAnimation(.easeOut(duration: 0.18)) {
            showPresetPicker = false
            showAddChoice = false
            showEditor = false
        }
    }

    private func closeEditor() {
        withAnimation(.easeOut(duration: 0.18)) {
            showEditor = false
            showAddChoice = false
            showPresetPicker = false
        }
    }

    private func saveSubject() {
        let newColorData = ColorData(color: editorColor)

        if let existing = editorSubject,
           let idx = dataManager.userSubjects.firstIndex(where: { $0.id == existing.id }) {
            dataManager.userSubjects[idx].name = trimmedEditorName
            dataManager.userSubjects[idx].color = newColorData
            dataManager.userSubjects[idx].isLK = editorIsLK
            dataManager.userSubjects[idx].iconName = editorIconName
            dataManager.userSubjects[idx].notes = optionalTrimmed(editorNotes)
            dataManager.userSubjects[idx].room = optionalTrimmed(editorRoom)
            dataManager.userSubjects[idx].teacher = optionalTrimmed(editorTeacher)
        } else {
            let newSubject = Subject(
                name: trimmedEditorName,
                color: newColorData,
                isLK: editorIsLK,
                iconName: editorIconName,
                notes: optionalTrimmed(editorNotes),
                room: optionalTrimmed(editorRoom),
                teacher: optionalTrimmed(editorTeacher)
            )
            dataManager.userSubjects.append(newSubject)
        }

        dataManager.saveUserSubjects()
        closeEditor()
    }

    private func deleteCurrentSubject() {
        guard let subject = editorSubject else { return }

        dataManager.userSubjects.removeAll { $0.id == subject.id }
        dataManager.saveUserSubjects()
        dataManager.abiExams.removeAll { $0.subjectId == subject.id }
        dataManager.saveAbiExams()
        closeEditor()
    }

    private func colorsMatch(_ lhs: Color, _ rhs: Color) -> Bool {
        ColorData(color: lhs) == ColorData(color: rhs)
    }

    private func normalizedSubjectName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func optionalTrimmed(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func subjectSubtitle(_ subject: Subject) -> String {
        var details = [subject.isLK == true ? "Leistungskurs" : "Grundkurs"]
        if let room = subject.room, !room.isEmpty {
            details.append("Raum \(room)")
        }
        if let teacher = subject.teacher, !teacher.isEmpty {
            details.append(teacher)
        }
        return details.joined(separator: " · ")
    }

    private func detailTextField(icon: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 22)

            TextField(placeholder, text: text)
                .textInputAutocapitalization(.words)
                .disableAutocorrection(true)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(Color.black.opacity(0.045))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func editorSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(.black.opacity(0.42))
                .textCase(.uppercase)

            content()
        }
        .padding(14)
        .background(.white.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.035), radius: 10, x: 0, y: 5)
    }
}

#Preview {
    NavigationStack {
        EditSubjectsView()
    }
}
