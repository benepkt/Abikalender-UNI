import SwiftUI
import PencilKit

// Variante A: Zwei Modi (Edit und Create), kein sichtbarer Typ-Umschalter
struct NoteDetailView: View {
    enum Mode {
        case edit(binding: Binding<Note>)
        case create(initialType: NoteType, onSave: (Note) -> Void)
    }

    let event: LearningEvent
    let mode: Mode

    @State private var canvasView = PKCanvasView()
    @State private var typedText: String = ""

    @Environment(\.dismiss) private var dismiss

    private var noteType: NoteType {
        switch mode {
        case .edit(let binding):
            return binding.wrappedValue.type
        case .create(let initialType, _):
            return initialType
        }
    }

    var body: some View {
        NavigationStack {
            VStack {
                if noteType == .handwritten {
                    PencilKitCanvas(canvasView: $canvasView)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemBackground)))
                        .padding()
                } else {
                    TextEditor(text: $typedText)
                        .font(.system(.body, design: .rounded))
                        .padding()
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemBackground)))
                        .padding()
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Speichern") {
                        save()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }
                }
            }
        }
        .onAppear {
            switch mode {
            case .edit(let binding):
                switch binding.wrappedValue.content {
                case .handwritten(let data):
                    if let drawing = try? PKDrawing(data: data) {
                        canvasView.drawing = drawing
                    }
                case .typed(let text):
                    typedText = text
                }
            case .create:
                break
            }
        }
    }

    private var title: String {
        switch mode {
        case .edit: return "Notiz bearbeiten"
        case .create: return "Neue Notiz"
        }
    }

    private func save() {
        switch mode {
        case .edit(let binding):
            switch noteType {
            case .handwritten:
                let data = canvasView.drawing.dataRepresentation()
                binding.wrappedValue.content = .handwritten(data)
            case .typed:
                binding.wrappedValue.content = .typed(typedText)
            }
        case .create(let initialType, let onSave):
            let newNote: Note
            switch initialType {
            case .handwritten:
                let data = canvasView.drawing.dataRepresentation()
                newNote = Note(
                    id: UUID(),
                    eventID: event.id,
                    type: .handwritten,
                    content: .handwritten(data),
                    createdAt: Date()
                )
            case .typed:
                newNote = Note(
                    id: UUID(),
                    eventID: event.id,
                    type: .typed,
                    content: .typed(typedText),
                    createdAt: Date()
                )
            }
            onSave(newNote)
        }
    }
}

struct PencilKitCanvas: UIViewRepresentable {
    @Binding var canvasView: PKCanvasView

    func makeUIView(context: Context) -> PKCanvasView {
        canvasView.drawingPolicy = .anyInput
        canvasView.tool = PKInkingTool(.pen, color: .black, width: 3)
        canvasView.backgroundColor = UIColor.systemBackground
        return canvasView
    }

    func updateUIView(_ uiView: PKCanvasView, context: Context) {}
}
