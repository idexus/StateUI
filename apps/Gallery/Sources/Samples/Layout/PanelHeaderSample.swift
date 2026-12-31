import StateUI

/// A list and a scrolling document with a local header each.
struct PanelHeaderSample: SampleContent, ExampleContent {
    static let id = "panelHeader"
    static let title = "Panel headers"
    static let summary = "Scroll a list or a note under its own header."
    static let scrolls = false
    static let fills = true

    // listing: PanelHeaderSample
    @State private var under = true
    @State private var edgeLook = ScrollEdgeLook.automatic

    var body: some View {
        Grid {
            HStack {
                Toggle("Under the headers", isOn: $under).kind(.switch)
                Picker([.automatic, .hard, .none], selection: $edgeLook) { "\($0)".titled }
                    .accessibilityLabel("Edge")
                    .kind(.segmented)
            }
            .spacing(16)
            .wraps(true)
            .gridRow(0)
            SplitView(.horizontal) {
                ItemsView(1..<61) { Text("File \($0).md").padding(horizontal: 12, vertical: 8) }
                    .ignoresSafeArea(under ? .top : [])
                    .safeAreaInset(edge: .top) { heading("Files") }
                    .id("files")

                ScrollView {
                    VStack { ForEach(1..<41) { Text("Line \($0) of the note") } }
                        .spacing(10).padding(12)
                }
                .ignoresSafeArea(under ? .top : [])
                .safeAreaInset(edge: .top) { heading("Note") }
                .id("note")
            }
            .scrollEdge($edgeLook, at: .top)
            .gridRow(1)
        }
        .rows(.automatic, .fill)
        .rowSpacing(12)
    }

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.weight(.semibold))
            .padding(horizontal: 12, vertical: 8)
    }
    // listing: end

    var notes: (any View)? {
        Text("Scroll either panel. With the switch on, rows pass beneath the header, which shows them as the edge says. "
            + "Turn it off to keep the rows below.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
