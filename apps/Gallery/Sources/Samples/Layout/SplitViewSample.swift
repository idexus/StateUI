import StateUI

/// Two views of a document and three panels with an independently drawn divider.
struct SplitViewSample: SampleContent, ExampleContent {
    static let id = "splitview"
    static let title = "SplitView"
    static let summary = "Drag a divider to resize the panels on either side."

    // listing: SplitViewSample
    @State private var vertical = false
    @State private var draft = "let value = 2"

    var body: some View {
        VStack {
            SplitView(vertical ? .vertical : .horizontal) {
                Text("let value = 1")
                    .fontSize(15)
                    .accessibilityLabel("Original")
                TextEditor($draft)
                    .accessibilityLabel("Working copy")
                    .accessibilityIdentifier("splitview.draft")
            }
            .height(160)
            .accessibilityIdentifier("splitview.comparison")

            Switch("Place working copy below", isOn: $vertical)
                .accessibilityIdentifier("splitview.vertical")

            // Drag the first handle: the third panel keeps its width.
            SplitView(.horizontal) {
                Surface(.teal).minimumWidth(32)
                Surface(.indigo).minimumWidth(32).splitLength(.proportional(2))
                Surface(.orange).minimumWidth(32)
            }
            .dividerThickness(10)
            .divider { divider in
                let resting: Color = divider.isHovered ? .lightGray : .gray
                Capsule()
                    .fill(divider.isResizing ? Color(hex: 0x90EE90) : resting)
                    .width(3)
                    .height(24)
                    .opacity(divider.isRevealed ? 1 : 0)
            }
            .height(100)
            .accessibilityIdentifier("splitview.panels")
        }
        .spacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Each axis remembers its divider positions. The capsule turns light green while you drag it and returns to gray when you release it.")
    }
}
