import StateUI

/// A bar standing in content: a list's own tools over its text.
struct ToolbarViewSample: SampleContent, ExampleContent {
    // listing: ToolbarViewSample
    @Environment(\.device) private var device
    @State private var list = "Milk, eggs"
    @State private var locked = false
    @State private var tools = true
    @State private var look = BarButtonStyle.automatic

    // The looks this platform gives a bar's buttons: the platform's own first.
    private var looks: [BarButtonStyle] {
        [.automatic, .plain, .glass, .rounded].filter {
            $0 == .automatic || device.honors(BarElementContract.barButtonStyle, on: ToolbarContract.self, value: $0)
        }
    }
    // listing: end

    static let id = "toolbarView"
    static let title = "Toolbar in content"
    static let summary = "A bar standing where you write it, holding what a page's bar holds."

    // listing: ToolbarViewSample
    var body: some View {
        VStack {
            Text("Add bread, lock the list, clear it from More, turn the tools off.")
                .font(.size(14))

            // The buttons' look, where the platform gives a bar more than its own.
            if looks.count > 1 {
                Picker(looks, selection: $look) { Self.name(of: $0) }
                    .kind(.segmented)
                    .accessibilityIdentifier("toolbarView.look")
            }

            Toggle("Tools", isOn: $tools).kind(.switch)
                .accessibilityIdentifier("toolbarView.tools")

            // The list's own bar, as wide as its room. What a page's bar holds stands on it the same way: a
            // button at its start, a setting, an action behind More.
            Toolbar {
                if tools {
                    Button("Add bread", action: add)
                        .isEnabled(!locked)
                        .placement(at: .start)
                    Toggle("Lock", isOn: $locked)
                    Button("Clear", action: clear)
                        .isEnabled(!locked)
                        .placement(at: .overflow)
                        .role(.destructive)
                }
            }
            .accessibilityIdentifier("toolbarView.bar")
            .barButtonStyle(look)

            Text(list.isEmpty ? "Nothing to buy" : list)
                .accessibilityIdentifier("toolbarView.list")
                .font(.size(17))

            Text(locked ? "Locked" : "Open")
                .font(.size(13))
                .textColor(Palette.subtle)
        }
        .spacing(16)
    }

    private static func name(of look: BarButtonStyle) -> String {
        switch look {
        case .automatic: "Automatic"
        case .plain: "Plain"
        case .glass: "Glass"
        case .rounded: "Rounded"
        }
    }

    private func add() {
        list += list.isEmpty ? "bread" : ", bread"
    }

    private func clear() {
        list = ""
    }
    // listing: end

    var notes: (any View)? {
        Text("A page says its own actions with `.toolbar { }`. A `Toolbar` is a view: it stands in the layout "
            + "holding it, wears a bar's look, and its items wear the styles of a bar at a page's foot.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
