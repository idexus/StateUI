import StateUI

/// One plan measures and places two fields in a row or a column.
struct AdaptiveFieldsSample: SampleContent, ExampleContent {
    static let id = "adaptiveFields"
    static let title = "Adaptive fields"
    static let summary = "Layout keeps two fields side by side while each gets its least width, and stacks them after."

    // listing: AdaptiveFieldsSample
    /// The size of the whole layout and one placement per field, in order.
    struct Plan {
        var size = Size.zero
        var placements: [Placement] = []
    }

    @State private var name = "Ada"
    @State private var city = "London"

    /// The slider sets the maximum width of the layout.
    @State private var room = Self.widest
    private static let widest = 300.0

    /// The narrowest a field stands.
    static let leastWidth = 110.0

    var body: some View {
        VStack {
            // The fields and the available width are enough to choose a layout.
            Layout([0, 1]) { index in
                TextField(index == 0 ? $name : $city)
                    .accessibilityIdentifier(index == 0 ? "adaptive.name" : "adaptive.city")
                    .minimumWidth(Self.leastWidth)
            } placements: { context in
                // Place each field in the space the parent assigned.
                Self.plan(context).placements
            }
            // Use the same rule to tell the parent how much room to reserve.
            .measure { context in
                Self.plan(context).size
            }
            .maximumWidth($room)
            .background(Palette.well)
            .accessibilityIdentifier("adaptive.fields")

            Layout([0, 1]) { index in
                Button(index == 0 ? "Clear both fields" : "Clear", action: clear)
                    .accessibilityIdentifier("adaptive.clear.\(index)")
            } placements: { context in
                let selected = Self.variant(context)
                return context.subviews.indices.map { $0 == selected ? Placement(context.bounds) : .measureOnly }
            }
            .measure { context in context.subviews[Self.variant(context)].sizeThatFits() }
            .maximumWidth($room)

            Slider($room)
                .accessibilityIdentifier("adaptive.room")
                .accessibilityLabel("Room")
                .minimum(160)
                .maximum(Self.widest)
        }
        .spacing(16)
    }

    private func clear() {
        name = ""
        city = ""
    }

    private static func variant(_ context: some LayoutContext<Int>) -> Int {
        let full = context.subviews[0].sizeThatFits().width
        return (context.proposal.width ?? max(200, full)) >= max(200, full) ? 0 : 1
    }

    /// Share a row equally while each field gets its least width. Otherwise give each the full width.
    @MainActor
    static func plan(_ context: some LayoutContext<Int>) -> Plan {
        let fields = context.subviews
        let gap = 12.0
        // Two fields and the gap fit in 232 points, even inside a narrow example card.
        let row = Double(fields.count) * leastWidth + gap * Double(max(fields.count - 1, 0))
        let width = context.proposal.width ?? row
        let sideBySide = row <= width

        var plan = Plan()
        var (across, down) = (0.0, 0.0)
        for field in fields {
            let share = sideBySide ? (width - gap * Double(fields.count - 1)) / Double(fields.count) : width
            // Measure again at the width the field will receive.
            let height = field.sizeThatFits(width: share).height
            plan.placements.append(Placement(Rect(x: across, y: down, width: share, height: height)))
            plan.size.height = max(plan.size.height, down + height)
            if sideBySide { across += share + gap } else { down += height + gap }
        }
        plan.size.width = width
        return plan
    }
    // listing: end

    var notes: (any View)? {
        Text("Type in a field, then drag the slider to narrow the row. The same fields move into a column "
            + "and the slider moves down to make room.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
