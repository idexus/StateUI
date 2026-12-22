import StateUI

/// Explicit native focus and soft-input actions.
struct KeyboardSample: SampleContent, ExampleContent {
    // listing: KeyboardSample
    @Environment(\.window) private var window
    @State private var name = ""
    @State private var note = ""
    @State private var said = ""
    @State private var editing = false

    @State private var first = Control<TextField>()
    // listing: end

    static let id = "keyboard"
    static let title = "Keyboard"
    static let summary = "Focus one field through its handle, or release whichever input is focused."

    var notes: (any View)? {
        Text("`focus()` and `unfocus()` are acts called through one field's handle. "
            + "`window.hideOnScreenKeyboard()` releases whichever input holds the focus, and answers "
            + "whether anything did. The outline follows focus across both fields. The window reports when "
            + "the on-screen keyboard is visible.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }

    // listing: KeyboardSample
    var body: some View {
        VStack {
            // `said` is read here, so the answer below builds this closure.
            DebugInfoLabel()

            VStack {
                TextField($name)
                    .accessibilityIdentifier("keyboard.name")
                    .accessibilityLabel("Name")
                    .placeholder("Name")
                    .control(first)

                TextField($note)
                    .accessibilityIdentifier("keyboard.note")
                    .accessibilityLabel("Note")
                    .placeholder("Note")
            }
            .spacing(8)
            .padding(4)
            .stroke(editing ? Palette.accent : Palette.outline)
            .lineWidth(1)
            .onFocusWithinChanged { editing = $0 }

            HStack {
                Button("Focus first", policy: .ignoreWhileRunning) { try await first.focus() }
                    .alignment(horizontal: .fill)

                Button("Unfocus first", policy: .ignoreWhileRunning) { try await first.unfocus() }
                    .alignment(horizontal: .fill)
            }
            .spacing(8)
            .wraps(true)

            Button("Close keyboard", policy: .ignoreWhileRunning) {
                said = try await window.hideOnScreenKeyboard()
                    ? "Focus released"
                    : "Nothing was focused"
            }

            let keyboard = window.isOnScreenKeyboardVisible ? "Keyboard visible" : "Keyboard hidden"
            Text(said.isEmpty ? keyboard : "\(keyboard) · \(said)")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(12)
    }
    // listing: end
}
