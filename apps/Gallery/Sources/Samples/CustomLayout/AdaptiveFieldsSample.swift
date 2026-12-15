import StateUI

/// One plan measures and places two fields in a row or a column.
struct AdaptiveFieldsSample: SampleContent, ExampleContent {
    static let id = "adaptiveFields"
    static let title = "Adaptive fields"
    static let summary = "Layout measures two fields and stacks them when they no longer fit side by side."

    // listing: AdaptiveFieldsSample
    /// The size of the whole layout and one placement per field, in order.
    struct Plan {
        var size = Size.zero
        var placements: [Placement] = []
    }

    @State private var name = "Ada"
    @State private var city = "London"

    /// The slider sets the maximum width of the layout.
    @State private var room = 640.0

    var body: some View {
        VStack {
            // The fields and the available width are enough to choose a layout.
            Layout([0, 1]) { index in
                TextField(index == 0 ? $name : $city)
                    .accessibilityIdentifier(index == 0 ? "adaptive.name" : "adaptive.city")
                    .minimumWidth(140)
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

            Slider($room)
                .accessibilityIdentifier("adaptive.room")
                .accessibilityLabel("Room")
                .minimum(160)
                .maximum(640)
        }
        .spacing(16)
    }

    /// Share a row equally if both fields fit. Otherwise give each the full width.
    @MainActor
    static func plan(_ context: some LayoutContext<Int>) -> Plan {
        let fields = context.subviews
        let gap = 12.0
        // Ask each field for its natural size before choosing the arrangement.
        let own = fields.map { $0.sizeThatFits() }
        let row = own.reduce(0) { $0 + $1.width } + gap * Double(max(own.count - 1, 0))
        let width = context.proposal.width ?? row
        let sideBySide = row <= width

        var plan = Plan()
        var (across, down) = (0.0, 0.0)
        for field in fields {
            let share = sideBySide ? (width - gap * Double(own.count - 1)) / Double(own.count) : width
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
