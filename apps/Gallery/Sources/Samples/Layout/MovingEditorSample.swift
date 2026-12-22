import StateUI

/// A document editor whose opening stays alive as its panel changes.
struct MovingEditorSample: SampleContent, ExampleContent {
    static let id = "movingEditor"
    static let title = "Moving an editor"
    static let summary = "Move the editor to the other panel and keep its selection."

    // listing: MovingEditorSample
    @State private var left = true
    @State private var draft = "Select a word and move the editor."
    @State private var opened = false
    @State private var path: [Int] = []

    var body: some View {
        VStack {
            HStack {
                Button("Move editor") { left.toggle() }
                    .accessibilityIdentifier("movingEditor.move")
                Button("Open as a page") { opened = true }
                    .accessibilityIdentifier("movingEditor.open")
            }
            .spacing(12)
            .wraps(true)
            panels("movingEditor")
                .identityScope(keeping: ["draft"])
                .height(180)
        }
        .spacing(12)
        .sheet(isPresented: $opened) {
            NavigationStack($path) {
                panels("movingEditor.page")
                    .pageTitle(left ? "Editing the original" : "Editing the review")
                    .identityScope(keeping: ["draft"])
                    .safeAreaInset(edge: .bottom) {
                        Button("Move editor") { left.toggle() }
                            .accessibilityIdentifier("movingEditor.page.move")
                    }
            } destination: { _ in
                Text("")
            }
        }
    }

    private func panels(_ name: String) -> some View {
        SplitView(.horizontal) {
            VStack {
                Text("Original")
                if left { editor(name).id("draft") }
            }
            VStack {
                Text("Review")
                if !left { editor(name).id("draft") }
            }
        }
    }

    private func editor(_ name: String) -> some View {
        TextEditor($draft)
            .height(120)
            .accessibilityIdentifier("\(name).draft")
    }
    // listing: end

    var notes: (any View)? {
        Text("""
            The parent reserves one ID for both panels. Only one panel shows the editor at a time. \
            On its own page, the title written inside the scope and the inset follows the editor.
            """)
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
