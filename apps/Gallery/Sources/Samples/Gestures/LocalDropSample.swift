import StateUI

/// Reordering labels by carrying their own values within a row.
struct LocalDropSample: SampleContent, ExampleContent {
    static let id = "localDrop"
    static let title = "Reorder labels"
    static let summary = "Carry a label to another place in the row."
    static let scrolls = false

    // listing: LocalDropSample
    enum LabelName: String, CaseIterable { case red = "Red", green = "Green", blue = "Blue" }

    @State private var area = LocalDrag<LabelName>()
    @State private var labels = LabelName.allCases
    private struct Move: Equatable {
        let label: LabelName
        let place: Int
    }
    @State private var target: Move?

    var body: some View {
        VStack {
            Text("Drag a label onto another to move it there.")
            ZStack {
                HStack {
                    ForEach(labels, id: \.self) { label in
                        ZStack { Text(label.rawValue) }
                            .width(80).height(48)
                            .stroke(labels.firstIndex(of: label) == target?.place ? Palette.accent : Palette.outline)
                            .lineWidth(2)
                            .dragValue(label, in: area)
                    }
                }
                .spacing(0)
            }
            .width(240).height(48)
            .onLocalDrop(in: area, proposing: proposal, preview: $target, perform: move)
            Button("Restore order") { labels = LabelName.allCases }
                .isEnabled(labels != LabelName.allCases)
        }
        .spacing(12)
    }

    private func proposal(_ drop: LocalDropUpdate<LabelName>) -> Move? {
        let over = drop.at.x >= 0 && drop.at.x < 240 && drop.at.y >= 0 && drop.at.y < 48
        let column = over ? Int(drop.at.x / 80) : nil
        let place = column.map { drop.layoutDirection == .rightToLeft ? labels.count - 1 - $0 : $0 }
        guard let place, let from = labels.firstIndex(of: drop.value), from != place else { return nil }
        return Move(label: drop.value, place: place)
    }

    private func move(_ action: Move) {
        guard let from = labels.firstIndex(of: action.label) else { return }
        let place = action.place
        var order = labels
        order.insert(order.remove(at: from), at: place)
        labels = order
    }
    // listing: end

    var notes: (any View)? {
        Text("The row receives the label and the release in its own coordinates. Dropping outside keeps the order.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
