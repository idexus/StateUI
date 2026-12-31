import StateUI

/// One model for the scene, asked to edit in the window it is told.
struct WindowEditorsSample: SampleContent, ExampleContent {
    // listing: WindowEditorsSample
    /// The scene's: every gallery window is handed the same one.
    let editors: WindowEditors

    @Environment(\.scene) private var scene
    @Environment(\.window) private var window
    @Environment(\.application) private var application

    @State private var draft = ""

    /// This window's handle of its field: a window's state is its view's.
    @State private var editor = Control<TextField>()
    @State private var said = "Open another gallery window, show this page in it, and ask from here."
    // listing: end

    static let id = "window-editors"
    static let title = "A handle in each window"
    static let summary = "One model for the scene, asked to edit in the window it is told."

    static var code: String { Listings.joined("WindowEditors", "WindowEditorsSample") }

    /// Devices whose host can present independent windows.
    static let formFactors: Set<FormFactor> = [.tablet, .desktop]

    // listing: WindowEditorsSample
    var body: some View {
        VStack {
            // The field tells the scene's model as it arrives and as it leaves.
            TextField($draft)
                .accessibilityIdentifier("windows.editor")
                .placeholder("This window's editor")
                .control(editor)
                .onCreated { [editors, editor, window] in editors.attach(editor, to: window) }
                .onDestroying { [editors, editor, window] in editors.detach(editor, from: window) }

            ForEach(Array(scene.windows.enumerated()), id: \.offset) { entry in
                Button(entry.element === window ? "Edit in this window" : "Edit in window \(entry.offset + 1)", policy: .ignoreWhileRunning) { await edit(in: entry.element, entry.offset + 1) }
                    .alignment(horizontal: .center)
                    .accessibilityIdentifier("windows.edit.\(entry.offset + 1)")
            }

            Button("New gallery window", policy: .ignoreWhileRunning) { try await application.openWindow() }
                .alignment(horizontal: .center)
                .accessibilityIdentifier("windows.open")

            Text(said)
                .accessibilityIdentifier("windows.said")
                .font(.size(13))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)
        }
        .spacing(12)
    }

    /// Asks the scene's model to edit in `window`, and says what it answered.
    private func edit(in window: WindowSession, _ number: Int) async {
        do {
            said = try await editors.focusEditor(in: window)
                ? "Window \(number): its editor took the focus."
                : "Window \(number): its editor declined it."
        } catch WindowEditors.Failure.noEditor {
            said = "Window \(number) shows no editor."
        } catch {
            said = "Window \(number): \(error)"
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("Each gallery window showing this page keeps a handle of its own field and tells the scene's model, "
            + "which keeps them by window. A button asks the model for one window: that window's field answers, "
            + "and a window not showing this page has no editor. A window behind takes the focus as its own - "
            + "where it stands, or coming forward, as its platform has it. Close a window, and the others "
            + "answer as before.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
