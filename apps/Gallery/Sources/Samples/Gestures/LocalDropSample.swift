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
        let destination: LabelName
    }
    @State private var target: Move?
    @State private var frames: FrameSet<LabelName>?

    var body: some View {
        VStack {
            Text("Drag a label onto another to move it there.")
            ZStack {
                HStack {
                    ForEach(labels, id: \.self) { label in
                        ZStack { Text(label.rawValue).alignment(horizontal: .center, vertical: .center) }
                            .width(80).height(48)
                            .stroke(label == target?.destination ? Palette.accent : Palette.outline)
                            .lineWidth(2)
                            .frameKey(label)
                            .dragValue(label, in: area)
                    }
                }
                .spacing(0)
            }
            .width(240).height(48)
            .onFramesChanged(for: LabelName.self) { frames = $0 }
            .onLocalDrop(in: area, proposing: proposal, preview: $target, perform: move)
            Button("Restore order") { labels = LabelName.allCases }
                .isEnabled(labels != LabelName.allCases)
        }
        .spacing(12)
    }

    private func proposal(_ drop: LocalDropUpdate<LabelName>) -> Move? {
        guard let destination = labels.first(where: { frames?.contains(drop.at, in: $0) == true }),
              destination != drop.value, labels.contains(drop.value) else { return nil }
        return Move(label: drop.value, destination: destination)
    }

    private func move(_ action: Move) {
        guard let from = labels.firstIndex(of: action.label),
              let place = labels.firstIndex(of: action.destination) else { return }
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
