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
    enum StudioTool: String, CaseIterable, Hashable, Codable {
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

    /// What one tab opens: a note's source, its read-only preview, or a tool.
    enum StudioItem: Hashable, SplitItem, Codable {
        case source(Int), preview(Int), tool(StudioTool)

        var splitDomain: StudioDomain {
            switch self {
            case .source, .preview: .document
            case .tool: .tool
            }
        }

        var title: String {
            switch self {
            case .source(let id): StudioFile(rawValue: id)?.title ?? "Document \(id)"
            case .preview(let id): (StudioFile(rawValue: id)?.title ?? "Document \(id)") + " preview"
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

    /// The notes the editor knows, by key - one set the gallery's windows share, so a note opened on its own edits
    /// the same words.
    @MainActor
    final class StudioDocuments {
        static let shared = StudioDocuments()

        /// The notes a link asked a window to show where no window opens beside it.
        @State var linked: [StudioItem] = []

        private let files: [StudioFile: StudioDocument] = [
            .readme: StudioDocument("# Studio\nNotes for the panel layout."),
            .todo: StudioDocument("- Check the panel layout"),
        ]

        subscript(id: Int) -> StudioDocument? {
            StudioFile(rawValue: id).flatMap { files[$0] }
        }
    }

    /// A tab's content: an editor for a note - read-only for its preview - the tool's icon for a tool.
    struct StudioTabBody: View {
        let item: StudioItem
        let documents: StudioDocuments

        var body: some View {
            switch item {
            case .source(let id), .preview(let id):
                if let document = documents[id] {
                    TextEditor(document.$text)
                        .isReadOnly(item == .preview(id))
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

    /// The link that opens notes on their own - `s-17` for README.md, `p-17` for its preview - and what a link names.
    enum StudioLink {
        static func key(of item: StudioItem) -> String? {
            switch item {
            case .source(let id): "s-\(id)"
            case .preview(let id): "p-\(id)"
            case .tool: nil
            }
        }

        static func address(of selection: SplitSelection<StudioItem>) -> String? {
            let keys = selection.tabs.compactMap { key(of: $0.item) }
            // A tool has no address: a selection holding one opens nothing elsewhere.
            return keys.count == selection.tabs.count ? GalleryLink.studio(keys) : nil
        }

        /// The notes a link names, in its order; nil where it names a file the editor does not know, or a tool.
        static func items(in address: String) -> [StudioItem]? {
            guard let keys = GalleryLink.studioKeys(in: address) else { return nil }
            let items = keys.compactMap { key -> StudioItem? in
                guard let id = Int(key.dropFirst(2)), StudioFile(rawValue: id) != nil else { return nil }
                return key.hasPrefix("s-") ? .source(id) : key.hasPrefix("p-") ? .preview(id) : nil
            }
            return items.count == keys.count ? items : nil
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

    @State private var documents = StudioDocuments.shared
    @State private var layout = Self.studioLayout()
    @State private var narrow = false
    @State private var shownLink: [StudioItem] = []
    @State private var kept: SplitLayoutArchive<StudioItem>?

    var body: some View {
        Grid {
            HStack {
                Switch("Narrow room", isOn: $narrow)
                Button("Keep layout").onClicked { kept = layout.archive() }
                Button("Restore layout").isEnabled(kept != nil).onClicked {
                    if let kept { try layout.restore(from: kept) }
                }
            }
            .spacing(12)
            workspace
                .maximumWidth(narrow ? 260 : 100_000)
                .maximumHeight(narrow ? 220 : 100_000)
                .gridRow(1)
        }
        .rows(.automatic, .fill)
        .rowSpacing(8)
        // A link the window could not open beside this one: its notes show here - one that came before this page
        // stood, as it is made, and one that comes while it stands. Each arrangement keeps its own selection, so the
        // first turn - a tall room measured after the page was made - shows the linked notes in the other one too.
        .onCreated { takeLinked() }
        .onChanged(documents.linked) { takeLinked() }
        .onChanged(layout.variant) {
            show(shownLink)
            shownLink = []
        }
    }

    private func takeLinked() {
        guard !documents.linked.isEmpty else { return }
        shownLink = documents.linked
        show(documents.linked)
        documents.linked = []
    }

    /// Shows the notes a link names in this window: an opening the editors show is chosen, one placed elsewhere or
    /// nowhere joins the editors, and a note open nowhere opens there.
    private func show(_ notes: [StudioItem]) {
        guard let editors = layout.region(named: "editors"), let group = layout.activeGroup(for: .document)
            ?? layout.groups(in: editors).first else { return }
        for item in notes {
            if let shown = layout.groups(in: editors).flatMap({ layout.tabs(in: $0) }).first(where: { $0.item == item }) {
                try? layout.select(shown.id)
            } else if let opened = layout.openTabs.first(where: { $0.item == item }) {
                try? layout.move(.tab(opened.id), to: .group(group))
            } else {
                _ = try? layout.open(item, at: .group(group))
            }
        }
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
                Button("Open preview").icon(.platform(.info)).showsText(false).style(.platform).id("preview")
                    .onClicked { try layout.open(.preview(file), at: .edge(of: group.id, .end)) }
            }
            if case .preview(let file)? = group.selected?.item {
                Button("Open source").icon(.platform(.edit)).showsText(false).style(.platform).id("source")
                    .onClicked { show([.source(file)]) }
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
        .externalAddress { StudioLink.address(of: $0) }
        .onCloseRequested { request in
            // A note with words not saved stays open; Save, and it closes.
            // A preview shows the same words: it closes whatever they hold.
            request.items.allSatisfy { item in
                guard case .source(let id) = item else { return true }
                return documents[id]?.isDirty != true
            }
        }
        .accessibilityIdentifier("studio.workspace")
    }
    // listing: end

    var notes: (any View)? {
        Text("Each panel has its own tabs and tools. A tool tab can go to any side panel but not to the editors; while you carry a tab, the panel it would land in lights up. Moving a divider resizes only the two panels beside it. A tall window shows two panels of the same eight tabs; Maximize fills the panel's region, or the whole workspace where no region is marked. A room too small for every panel shows one, with a choice of panels before its tabs. A note with words not yet saved does not close until you save it. Open separately opens a note in a window of its own - its own tabs over the same words - or, where no window opens beside this one, shows it here. Keep layout remembers the panels, tabs and sizes; Restore layout brings them back, tabs closed since staying closed.")
    }
}
