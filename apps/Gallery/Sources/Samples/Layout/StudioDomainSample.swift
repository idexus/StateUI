import StateUI

/// A notes editor: documents in the middle panel, tool panels around it.
struct StudioDomainSample: SampleContent, ExampleContent {
    static let id = "studioDomain"
    static let title = "SplitWorkspace"
    static let summary = "Panels of tabs around two notes. Drag a tab to another panel; a narrow room shows one."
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
                    Image(.platform(icon.glyph))
                        .width(26).height(26)
                        .horizontalAlignment(.center)
                        .verticalAlignment(.center)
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

    /// Eight openings in two arrangements: four panels across a wide window - Files and Search, the editors, Tasks
    /// and Alerts below them, Calendar and Clock - and two down a tall one, Files joining Tasks and Alerts below.
    @MainActor
    static func studioLayout() -> SplitLayout<StudioItem> {
        SplitLayout(
            openings: [
                .init("readme", .source(17)), .init("todo", .source(18)),
                .init("files", .tool(.files)), .init("search", .tool(.search)),
                .init("calendar", .tool(.calendar)), .init("clock", .tool(.clock)),
                .init("tasks", .tool(.tasks)), .init("alerts", .tool(.alerts)),
            ],
            landscape: .columns(
                .region("left", title: "Left panel", accepting: .tool,
                        content: .group("leftTabs", tabs: ["files", "search"], selected: "files"))
                    .size(.automatic, minimum: 128, maximum: 260),
                .rows(
                    .region("editors", title: "Editors", accepting: .document,
                            content: .group("documentTabs", tabs: ["readme", "todo"], selected: "readme")),
                    .region("bottom", title: "Bottom panel", accepting: .tool,
                            content: .group("bottomTabs", tabs: ["tasks", "alerts"], selected: "tasks"))
                        .size(.automatic, minimum: 96, maximum: 240)
                        .maximizationScope()
                ),
                .region("side", title: "Right panel", accepting: .tool,
                        content: .group("sideTabs", tabs: ["calendar", "clock"], selected: "calendar"))
                    .size(.automatic, minimum: 128, maximum: 260)
            ),
            portrait: .rows(
                .region("editors", title: "Editors", accepting: .document,
                        content: .group("documentTabs", tabs: ["readme", "todo"], selected: "readme")),
                .region("bottom", title: "Bottom panel", accepting: .tool,
                        content: .group("bottomTabs", tabs: ["files", "tasks", "alerts"], selected: "tasks"))
                    .size(.automatic, minimum: 96, maximum: 240)
                    .maximizationScope()
            )
        )
    }

    @State private var documents = StudioDocuments()
    @State private var layout = Self.studioLayout()
    @State private var narrow = false

    var body: some View {
        Grid {
            Switch("Narrow room", isOn: $narrow)
            workspace
                .maximumWidth(narrow ? 260 : 100_000)
                .maximumHeight(narrow ? 220 : 100_000)
                .gridRow(1)
        }
        .rows(.automatic, .fill)
        .rowSpacing(8)
    }

    /// The editor's panels, with a tool and a choice for each panel's header.
    private var workspace: some View {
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
                Button("Save").icon(.platform(.download)).showsText(false).style(.platform).id("save")
                    .onClicked { documents[file]?.save() }
                Button("Open beside").icon(.platform(.add)).showsText(false).style(.platform).id("beside")
                    .onClicked { try layout.open(.source(file), at: .edge(of: group.id, .end)) }
            }
            if group.domain == .tool {
                Button("Add Tasks").icon(.platform(.checkmark)).showsText(false).style(.platform).id("addTasks")
                    .onClicked { try layout.open(.tool(.tasks), at: .group(group.id)) }
            }
            if let tab = group.selected {
                let maximized = layout.isMaximized(tab.id)
                Button(maximized ? "Restore" : "Maximize").icon(.platform(maximized ? .down : .up)).showsText(false).style(.platform)
                    .id("maximize")
                    .onClicked {
                        if layout.isMaximized(tab.id) { try layout.restore(tab.id) } else { try layout.maximize(tab.id) }
                    }
            }
        }
        .emptyGroup { group in
            if group.domain == .document {
                Button("Open README.md").onClicked { try layout.open(.source(17), at: .group(group.id)) }
            } else {
                Button("Open Files").onClicked { try layout.open(.tool(.files), at: .group(group.id)) }
            }
        }
        .onCloseRequested { request in
            // A note with words not saved stays open; Save, and it closes.
            request.items.allSatisfy { item in
                guard case .source(let id) = item else { return true }
                return documents[id]?.isDirty != true
            }
        }
        .accessibilityIdentifier("studio.workspace")
    }
    // listing: end

    var notes: (any View)? {
        Text("Each panel has its own tabs and tools. A tool tab can go to any side panel but not to the editors; while you carry a tab, the panel it would land in lights up. Moving a divider resizes only the two panels beside it. A tall window shows two panels of the same eight tabs; Maximize fills the panel's region, or the whole workspace where no region is marked. A room too small for every panel shows one, with a choice of panels before its tabs. A note with words not yet saved does not close until you save it.")
    }
}
