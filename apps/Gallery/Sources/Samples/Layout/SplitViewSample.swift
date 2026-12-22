import StateUI

/// Two views of a document and three panels with an independently drawn divider.
struct SplitViewSample: SampleContent, ExampleContent {
    static let id = "splitview"
    static let title = "SplitView"
    static let summary = "Drag a divider to resize the panels on either side."

    // listing: SplitViewSample
    @State(persistentKey: .splitComparison) private var comparison = SplitViewLayout()
    @State private var vertical = false
    @State private var draft = "let value = 2"
    @State private var look = Look.dots

    /// A standard look of the dividers, or a drawing of the sample's own.
    enum Look: CaseIterable, Equatable {
        case line, capsule, dots, own
    }

    var body: some View {
        VStack {
            // Its sizes, each axis's, kept across launches.
            SplitView(vertical ? .vertical : .horizontal, layout: $comparison) {
                Text("let value = 1")
                    .font(.size(15))
                    .accessibilityLabel("Original")
                    .id("original")
                TextEditor($draft)
                    .accessibilityLabel("Working copy")
                    .accessibilityIdentifier("splitview.draft")
                    .id("working")
            }
            .height(160)
            .accessibilityIdentifier("splitview.comparison")

            Toggle("Place working copy below", isOn: $vertical).kind(.switch)
                .accessibilityIdentifier("splitview.vertical")

            Button("Swap panel sizes", action: swapSizes)
                .accessibilityIdentifier("splitview.swap")

            Button("Reset sizes") { comparison = SplitViewLayout() }
                .isEnabled(comparison != SplitViewLayout())
                .accessibilityIdentifier("splitview.reset")

            // Drag the first handle: the third panel keeps its width.
            panels
                .height(100)
                .accessibilityIdentifier("splitview.panels")

            Picker(Look.allCases, selection: $look) { "\($0)".titled }
                .accessibilityIdentifier("splitview.look")
        }
        .spacing(12)
    }

    private func swapSizes() {
        let axis: Orientation = vertical ? .vertical : .horizontal
        var sizes = comparison
        let original = sizes[panel: .text("original"), along: axis]
        let working = sizes[panel: .text("working"), along: axis]
        guard original != working else { return }
        sizes[panel: .text("original"), along: axis] = working
        sizes[panel: .text("working"), along: axis] = original
        comparison = sizes
    }

    private var panels: SplitView {
        let panels = SplitView(.horizontal) {
            Surface(.teal).minimumWidth(32)
            Surface(.indigo).minimumWidth(32).splitLength(.proportional(2))
            Surface(.orange).minimumWidth(32)
        }
        switch look {
        case .line: return panels.dividerStyle(.line)
        case .capsule: return panels.dividerStyle(.capsule)
        case .dots: return panels.dividerStyle(.dots)
        case .own:
            // A divider wide enough for the capsule, so it stands between the panels and on neither.
            return panels.dividerThickness(10).divider { divider in
                Capsule()
                    .fill(divider.isResizing ? Color.green : divider.isHovered ? .orange : .gray)
                    .width(6)
                    .height(40)
                    .opacity(divider.isRevealed ? 1 : 0)
            }
        }
    }
    // listing: end

    var notes: (any View)? {
        Text("Resize the comparison, then choose Swap panel sizes to exchange the widths or heights on the current "
            + "axis. Each axis remembers its divider positions across launches until Reset sizes. Move the pointer "
            + "over the panels to show the capsule or the dots on every divider - the dots in a narrower divider of "
            + "their own; each turns the accent under the pointer and while you drag it, and a line always stands. "
            + "Own draws a capsule of the sample's own: orange under the pointer, green while you drag it.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}

extension PersistentKey where Value == SplitViewLayout {
    /// The SplitView sample's comparison: the sizes the user gave it.
    static let splitComparison = PersistentKey("dev.stateui.gallery.splitComparison")
}
