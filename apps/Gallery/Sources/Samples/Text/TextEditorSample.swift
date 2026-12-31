import StateUI

/// Text of several lines, in an editor of a stated height and one that grows.
struct TextEditorSample: SampleContent, ExampleContent {
    // listing: TextEditorSample
    @State private var draft = ""
    // listing: end

    static let id = "textEditor"
    static let title = "TextEditor"
    static let summary = "A TextField with room: several lines, and a size that can follow the text."

    // listing: TextEditorSample
    var body: some View {
        VStack {
            // The count of characters below reads `draft`, so every keystroke
            // builds this closure; the two editors are handed the state.
            DebugInfoLabel()

            // The same text in both editors, so typing in either moves the
            // other - and only the right one grows with it.
            Grid {
                VStack {
                    Text("a stated height")
                        .font(.size(12))
                        .textColor(Palette.subtle)

                    TextEditor($draft)
                        .accessibilityIdentifier("editor.notes")
                        .accessibilityLabel("Notes")
                        .placeholder("Anything worth remembering")
                        .height(110)
                }
                .spacing(4)

                VStack {
                    Text(".growsWithText(true)")
                        .font(.size(12))
                        .textColor(Palette.subtle)

                    TextEditor($draft)
                        .accessibilityIdentifier("editor.notes.growsWithText")
                        .accessibilityLabel("Notes, sized by the text")
                        .placeholder("The same text, sized by it")
                        .growsWithText(true)
                }
                .spacing(4)
                .alignment(vertical: .top)
                .gridColumn(1)
            }
            .columns(.fill, .fill)
            .columnSpacing(12)

            Text(draft.isEmpty ? "nothing written yet" : "\(draft.count) character(s)")
                .font(.size(12))
                .textColor(Palette.subtle)
                .textAlignment(horizontal: .center)

            Button("Clear") { draft = "" }
                .alignment(horizontal: .center)
                .isEnabled(!draft.isEmpty)
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? { nil }
}
