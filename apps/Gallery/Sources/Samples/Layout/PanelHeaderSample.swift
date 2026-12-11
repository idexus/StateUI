import StateUI

/// A workspace whose panels' content runs under their headers - a list of files and a note - or stands below them.
struct PanelHeaderSample: SampleContent, ExampleContent {
    static let id = "panelHeader"
    static let title = "Panel headers"
    static let summary = "A panel's content running under its header, its first row stopping clear of it."
    static let scrolls = false
    static let fills = true

    // listing: PanelHeaderSample
    enum Sheet: String, SplitItem { case files, note }

    @State private var layout = SplitLayout<Sheet>(.columns(.group([.files]), .group([.note])))
    @State private var under = true

    var body: some View {
        // The switch as tall as it asks, the workspace filling the rest of the room.
        Grid {
            Toggle("Under the headers", isOn: $under).kind(.switch).gridRow(0)
            SplitWorkspace($layout) { tab in
                SplitTab(tab.item == .files ? "Files" : "Note") {
                    // A grid's one cell fills the panel, so its list stands as tall as the panel.
                    Grid {
                        if tab.item == .files {
                            ItemsView(1..<61) { Text("File \($0).md").padding(horizontal: 12, vertical: 8) }
                        } else {
                            ScrollView { VStack { ForEach(1..<41) { Text("Line \($0) of the note") } }.spacing(10).padding(12) }
                        }
                    }
                    .ignoresSafeArea(under ? .top : [])
                }
            }
            .panelShape(.roundedRectangle(12))
            .gridRow(1)
        }
        .rows(.automatic, .fill)
        .rowSpacing(12)
    }
    // listing: end

    var notes: (any View)? {
        Text("Scroll a panel: its rows pass under its header, the first stopping clear of it; with the switch off they stand below it.")
            .font(.size(12))
            .textColor(Palette.subtle)
    }
}
