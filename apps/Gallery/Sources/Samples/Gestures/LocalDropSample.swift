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
    @State private var target: Int?

    var body: some View {
        VStack {
            Text("Drag a label onto another to move it there.")
            ZStack {
                HStack {
                    ForEach(labels, id: \.self) { label in
                        ZStack { Text(label.rawValue) }
                            .width(80).height(48)
                            .stroke(labels.firstIndex(of: label) == target ? Palette.accent : Palette.outline)
                            .lineWidth(2)
                            .dragValue(label, in: area)
                    }
                }
                .spacing(0)
            }
            .width(240).height(48)
            .onLocalDrop(in: area, receive)
            Button("Restore order") { labels = LabelName.allCases }
                .isEnabled(labels != LabelName.allCases)
        }
        .spacing(12)
    }

    private func receive(_ label: LabelName, _ phase: GesturePhase, _ point: Point, _ direction: LayoutDirection) {
        let over = point.x >= 0 && point.x < 240 && point.y >= 0 && point.y < 48
        let column = over ? Int(point.x / 80) : nil
        let place = column.map { direction == .rightToLeft ? labels.count - 1 - $0 : $0 }
        target = phase == .began || phase == .changed ? place : nil
        guard phase == .ended, let place, let from = labels.firstIndex(of: label), from != place else { return }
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
