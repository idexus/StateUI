import StateUI

/// A page's actions coming and going with the page: a pushed page's own stand nearer the title, the gallery's keep
/// their place, and back the bar stands as it stood.
struct ToolbarLayersSample: SampleContent, ExampleContent {
    // listing: ToolbarLayersSample
    /// Where the gallery is: the button pushes a page onto its stack.
    let nav: Navigation

    /// How many times this page's own Refresh was pressed.
    @State private var refreshed = 0
    // listing: end

    static let id = "toolbarLayers"
    static let title = "Toolbar layers"
    static let summary = "A pushed page's own actions joining the bar, and leaving with the page."

    static var code: String { Listings.joined("ToolbarLayerPage", "ToolbarLayersSample") }

    // listing: ToolbarLayersSample
    var body: some View {
        VStack {
            DebugInfoLabel()

            Text("Refreshed \(refreshed) time(s)")
                .font(.size(17))

            Text("Open a page, look at the bar, then go back.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Button("Open a page with its own actions") { nav.push(.layer(1)) }
                .accessibilityIdentifier("layers.open")
        }
        .spacing(12)
        .toolbar {
            Button("Refresh") { refreshed += 1 }
                .id("layers.refresh")
                .accessibilityIdentifier("layers.refresh")
        }
    }
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("Every page declares its own actions where their state lives; the gallery's "
                + "sidebar view declares Inspector and Home once, over every page of its detail.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("A pushed page shows its own actions, none of the page under it, nearer the "
                + "title than the gallery's at the edge; going back takes them away with it.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }
}
