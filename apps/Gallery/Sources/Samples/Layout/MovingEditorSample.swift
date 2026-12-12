import StateUI

/// A document editor whose opening stays alive as its panel changes.
struct MovingEditorSample: SampleContent, ExampleContent {
    static let id = "movingEditor"
    static let title = "Moving an editor"
    static let summary = "Move the editor to the other panel and keep its selection."

    // listing: MovingEditorSample
    @State private var left = true
    @State private var draft = "Select a word and move the editor."

    var body: some View {
        VStack {
            Button("Move editor") { left.toggle() }
                .accessibilityIdentifier("movingEditor.move")
            SplitView(.horizontal) {
                VStack {
                    Text("Original")
                    if left { editor.id("draft") }
                }
                VStack {
                    Text("Review")
                    if !left { editor.id("draft") }
                }
            }
            .identityScope(keeping: ["draft"])
            .height(180)
        }
    }

    private var editor: some View {
        TextEditor($draft).accessibilityIdentifier("movingEditor.draft")
    }
    // listing: end

    var notes: (any View)? {
        Text("Both panels reserve the same editor in the surrounding split’s identity scope.")
    }
}
