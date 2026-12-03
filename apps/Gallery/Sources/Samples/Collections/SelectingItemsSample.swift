import StateUI

/// Rows selected by the handful, and the list scrolled to a row from code.
private struct PickList: ExampleContent {
    // listing: PickList
    @State private var selectedRowIDs: Set<Int> = []
    @State private var list = Control<ItemsView<Int>>()

    var body: some View {
        Grid {
            HStack {
                Button("Top")
                    .onClicked(policy: .cancelPrevious) { try await list.scroll(to: 0, alignment: .start) }

                Button("Row 500")
                    .onClicked(policy: .cancelPrevious) { try await list.scroll(to: 500, alignment: .start) }

                Button("Clear")
                    .isEnabled(!selectedRowIDs.isEmpty)
                    .onClicked { selectedRowIDs = [] }
            }
            .spacing(10)
            .horizontalAlignment(.center)
            .gridRow(0)

            // A Set binding: as many selected as the user likes.
            ItemsView(0..<1_000) { number in
                Text("Row \(number)")
                    .fontSize(14)
                    .padding(horizontal: 14, vertical: 10)
            }
            .selection($selectedRowIDs)
            .control(list)
            .gridRow(1)

            DebugInfoLabel()
                .gridRow(2)

            Text("\(selectedRowIDs.count) selected")
                .fontSize(13)
                .textColor(Palette.accent)
                .gridRow(2)
        }
        .rows(.automatic, .fill, .automatic)
        .rowSpacing(10)
    }
    // listing: end

    var notes: (any View)? {
        Text("Select several rows; Row 500 scrolls there.")
            .fontSize(12)
            .textColor(Palette.subtle)
    }
}

/// Several rows selected at once, and the list moved to a row from code.
struct SelectingItemsSample: SampleContent {
    static let id = "selectingItems"
    static let title = "Selecting items"
    static let summary = "Rows selected by the handful, and the list scrolled to a row from code."

    static let scrolls = false
    static let fills = true

    var examples: [Example] {
        [Example(PickList())]
    }
}
