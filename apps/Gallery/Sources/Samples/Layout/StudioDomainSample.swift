import StateUI

/// A notes editor: documents in the middle panel, tool panels around it.
struct StudioDomainSample: SampleContent, ExampleContent {
    static let id = "studioDomain"
    static let title = "SplitWorkspace"
    static let summary = "Panels of tabs around two notes. Drag a tab to another panel or a divider to resize panels."
    static let scrolls = false
    static let fills = true

    // listing: StudioDomainSample
    /// The two kinds of content: a region accepts one.
    enum StudioDomain: Hashable { case document, tool }

    /// A tool tab, named as its Home screen icon.
    enum StudioTool: String, CaseIterable, Hashable {
        case files = "Files", search = "Search", calendar = "Calendar"
        case clock = "Clock", tasks = "Tasks", alerts = "Alerts"

        @MainActor var homeIcon: HomeScreenSample.HomeIcon {
            guard let icon = HomeScreenSample.all.first(where: { $0.name == rawValue }) else {
                preconditionFailure("No Home screen icon named \(rawValue)")
            }
            return icon
        }
    }

    /// A note, by its stable key.
    enum StudioFile: Int, Hashable {
        case readme = 17, todo = 18

        var title: String {
            switch self {
            case .readme: "README.md"
            case .todo: "TODO.md"
            }
        }
    }

    /// What one tab opens: a note's source or a tool.
    enum StudioItem: Hashable, SplitItem {
        case source(Int), tool(StudioTool)

        var splitDomain: StudioDomain {
            switch self {
            case .source: .document
            case .tool: .tool
            }
        }

        var title: String {
            switch self {
            case .source(let id): StudioFile(rawValue: id)?.title ?? "Document \(id)"
            case .tool(let tool): tool.rawValue
            }
        }
    }

    /// One note's text, shared by every tab that opens it, and the text last saved.
    @MainActor
    final class StudioDocument {
        @State var text: String
        @State private var savedText: String

        var isDirty: Bool { text != savedText }

        init(_ text: String) {
            _text = State(wrappedValue: text)
            _savedText = State(wrappedValue: text)
        }

        func save() { savedText = text }
    }

    /// The notes the editor knows, by key.
    @MainActor
    final class StudioDocuments {
        private let files: [StudioFile: StudioDocument] = [
            .readme: StudioDocument("# Studio\nNotes for the panel layout."),
            .todo: StudioDocument("- Check the panel layout"),
        ]

        subscript(id: Int) -> StudioDocument? {
            StudioFile(rawValue: id).flatMap { files[$0] }
        }
    }

    /// A tab's content: an editor for a note, the tool's icon for a tool.
    struct StudioTabBody: View {
        let item: StudioItem
        let documents: StudioDocuments

        var body: some View {
            switch item {
            case .source(let id):
                if let document = documents[id] {
                    TextEditor(document.$text)
                        .accessibilityLabel(item.title)
                } else {
                    Text("No document \(id).")
                }
            case .tool(let tool):
                let icon = tool.homeIcon
                VStack {
                    ZStack {
                        Image(.platform(icon.glyph))
                            .width(26).height(26)
                            .horizontalAlignment(.center).verticalAlignment(.center)
                    }
                    .background(icon.color)
                    .shape(.roundedRectangle(14))
                    .width(60).height(60)
                    .horizontalAlignment(.center)
                    Text(icon.name).horizontalAlignment(.center)
                }
                .spacing(6)
                .verticalAlignment(.center)
            }
        }
    }

    /// The divider's capsule: light green while dragged, gray at rest.
    struct StudioGrip: View {
        let grip: SplitDividerContext

        var body: some View {
            let vertical = grip.orientation == .vertical
            let resting: Color = grip.isHovered ? .lightGray : .gray
            Capsule()
                .fill(grip.isResizing ? Color(hex: 0x90EE90) : resting)
                .width(vertical ? 3 : 24)
                .height(vertical ? 24 : 3)
                .opacity(grip.isRevealed ? 1 : 0)
        }
    }

    /// The editors in the middle, Files and Search on the left, Calendar and Clock on the right, Tasks and Alerts below.
    @MainActor
    static func studioLayout() -> SplitLayout<StudioItem> {
        SplitLayout(regions: .columns(
            .region("left", title: "Left panel", accepting: .tool,
                    content: .group([.tool(.files), .tool(.search)]))
                .size(.automatic, minimum: 128, maximum: 260),
            .rows(
                .region("editors", title: "Editors", accepting: .document,
                        content: .group([.source(17), .source(18)])),
                .region("bottom", title: "Bottom panel", accepting: .tool,
                        content: .group([.tool(.tasks), .tool(.alerts)]))
                    .size(.automatic, minimum: 96, maximum: 240)
            ),
            .region("side", title: "Right panel", accepting: .tool,
                    content: .group([.tool(.calendar), .tool(.clock)]))
                .size(.automatic, minimum: 128, maximum: 260)
        ))
    }

    @State private var documents = StudioDocuments()
    @State private var layout = Self.studioLayout()

    var body: some View {
        SplitWorkspace($layout) { tab in
            let described = SplitTab(tab.item.title) {
                StudioTabBody(item: tab.item, documents: documents)
            }
            if case .tool(let tool) = tab.item { return described.icon(.platform(tool.homeIcon.glyph)) }
            return described
        }
        .panelShape(.roundedRectangle(12))
        .dividerThickness(10)
        .divider { grip in StudioGrip(grip: grip) }
        .panelToolbar { group in
            if case .source(let file)? = group.selected?.item {
                Button("Save").icon(.platform(.download)).showsText(false).id("save")
                    .onClicked { documents[file]?.save() }
                Button("Open beside").icon(.platform(.add)).showsText(false).id("beside")
                    .onClicked { try layout.open(.source(file), at: .edge(of: group.id, .end)) }
            }
            if group.domain == .tool {
                Button("Add Tasks").icon(.platform(.checkmark)).showsText(false).id("addTasks")
                    .onClicked { try layout.open(.tool(.tasks), at: .group(group.id)) }
            }
        }
        .emptyGroup { group in
            if group.domain == .document {
                Button("Open README.md").onClicked { try layout.open(.source(17), at: .group(group.id)) }
            } else {
                Button("Open Files").onClicked { try layout.open(.tool(.files), at: .group(group.id)) }
            }
        }
        .accessibilityIdentifier("studio.workspace")
    }
    // listing: end

    var notes: (any View)? {
        Text("Each panel has its own tabs and tools. A tool tab can go to any side panel but not to the editors; while you carry a tab, the panel it would land in lights up. Moving a divider resizes only the two panels beside it.")
    }
}
