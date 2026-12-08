import StateUI

/// A notes editor: documents in the middle panel, tool panels around it.
struct StudioDomainSample: SampleContent, ExampleContent {
    static let id = "studioDomain"
    static let title = "SplitWorkspace"
    static let summary = "Panels of tabs around two notes, here in a room that shows one; Open workspace shows all."
    static let scrolls = false
    static let fills = true

    static var code: String { Listings.joined("StudioDomainSample", "StudioWorkspacePage") }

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
        /// Whether its words are kept from editing.
        @State var isLocked = false

        var isDirty: Bool { text != savedText }

        init(_ text: String) {
            _text = State(wrappedValue: text)
            _savedText = State(wrappedValue: text)
        }

        func save() { savedText = text }

        /// The words as last saved again.
        func revert() { text = savedText }

    }

    /// The notes the editor knows, by key - one set the gallery's windows share, so a note opened on its own edits
    /// the same words.
    @MainActor
    final class StudioDocuments {
        static let shared = StudioDocuments()

        /// The notes a link asked a window to show where no window opens beside it.
        @State var linked: SplitBookmark<String>?

        private let files: [StudioFile: StudioDocument] = [
            .readme: StudioDocument("# Studio\nNotes for the panel layout."),
            .todo: StudioDocument("- Check the panel layout"),
        ]

        subscript(id: Int) -> StudioDocument? {
            StudioFile(rawValue: id).flatMap { files[$0] }
        }

        /// Every note's words saved.
        func saveAll() {
            for note in files.values { note.save() }
        }

        /// The notes closing `items` takes the last tab of, of those holding words not saved: none where a tab of
        /// the note stays among `staying`, nor for a preview, which shows the words it does not hold.
        func unsaved(closing items: [StudioItem], staying: [StudioItem]) -> [(title: String, note: StudioDocument)] {
            items.compactMap { item in
                guard case .source(let id) = item, !staying.contains(item), let note = self[id], note.isDirty else {
                    return nil
                }
                return (item.title, note)
            }
        }

        /// Whether a close the user asked for goes on: at once where it closes no note's last tab holding words not
        /// saved - another tab of the note keeps them - else as the user answers over `window`: save them, close
        /// leaving them unsaved with the note - which every window showing it still shows - or keep the note open.
        /// No answer loses words, whether or not the close it answers still comes to pass.
        func closes(
            _ request: SplitCloseRequest<StudioItem>, in layout: SplitLayout<StudioItem>, asking window: WindowSession
        ) async -> Bool {
            let staying = layout.openTabs.filter { !request.tabs.contains($0.id) }.map(\.item)
            let unsaved = unsaved(closing: request.items, staying: staying)
            guard !unsaved.isEmpty else { return true }
            let names = unsaved.map(\.title).joined(separator: ", ")
            let choice = try? await window.chooseAction(
                "Save the changes to \(names)?", among: [UnsavedChoice.save, .closeUnsaved], caption: \.title)
            switch choice {
            case .save?: unsaved.forEach { $0.note.save() }
            case .closeUnsaved?: break
            case nil: return false
            }
            return true
        }
    }

    /// What the user does with words not saved in a note they close.
    enum UnsavedChoice: Equatable {
        case save, closeUnsaved

        var title: String { self == .save ? "Save" : "Close Without Saving" }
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
                        .isReadOnly(item == .preview(id) || document.isLocked)
                        .background(Palette.field)
                        .accessibilityLabel(item.title)
                } else {
                    Text("No document \(id).")
                }
            case .tool(let tool):
                let icon = tool.homeIcon
                VStack {
                    Image(.platform(icon.glyph))
                        .width(20).height(20)
                        .horizontalAlignment(.center)
                        .verticalAlignment(.center)
                    Text(icon.name).horizontalAlignment(.center)
                }
                .spacing(6)
                .verticalAlignment(.center)
            }
        }
    }

    /// The link that opens notes on their own: `s-17` for README.md, `p-17` for its preview, and `g-` with the
    /// bookmark's coding for a panel - its notes in their order and the one it shows. A tool has no link.
    enum StudioLink {
        static func resource(of item: StudioItem) -> String? {
            switch item {
            case .source(let id): "s-\(id)"
            case .preview(let id): "p-\(id)"
            case .tool: nil
            }
        }

        /// The note `resource` names; nil for a file the editor does not know.
        static func item(_ resource: String) -> StudioItem? {
            let kind = resource.prefix(2), number = resource.dropFirst(2)
            guard let id = Int(number), String(id) == number, StudioFile(rawValue: id) != nil else { return nil }
            return kind == "s-" ? .source(id) : kind == "p-" ? .preview(id) : nil
        }

        static func address(of selection: SplitSelection<StudioItem>) -> String? {
            selection.bookmark(mapping: resource).flatMap(address(of:))
        }

        /// One spelling for each bookmark - its JSON text in the base64 a link carries - and none past what a link
        /// is read with.
        static func address(of mark: SplitBookmark<String>) -> String? {
            if let single = mark.singleResource { return GalleryLink.studio(single) }
            guard let json = try? mark.json else { return nil }
            let named = "g-" + Base64URL.encode(json)
            return named.utf8.count <= longest ? GalleryLink.studio(named) : nil
        }

        /// The bookmark a link carries, in any spelling of its JSON; nil where it names a file the editor does not
        /// know, or no bookmark.
        static func bookmark(in address: String) -> SplitBookmark<String>? {
            guard let named = GalleryLink.studioResource(in: address), named.utf8.count <= longest else { return nil }
            let mark = named.hasPrefix("g-")
                ? Base64URL.decode(named.dropFirst(2)).flatMap { SplitBookmark(json: $0) }
                : SplitBookmark(single: named)
            guard let mark, mark.resources.allSatisfy({ item($0) != nil }) else { return nil }
            return mark
        }

        private static let longest = 2048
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
                        content: .group(["files", "search"], selected: "files"))
                    .size(.automatic, minimum: 128, maximum: 260),
                .rows(
                    .region("editors", title: "Editors", accepting: .document,
                            content: .group(["readme", "todo"], selected: "readme")),
                    .region("bottom", title: "Bottom panel", accepting: .tool,
                            content: .group(["tasks", "alerts"], selected: "tasks"))
                        .size(.automatic, minimum: 96, maximum: 240)
                        .maximizationScope()
                ),
                .region("side", title: "Right panel", accepting: .tool,
                        content: .group(["calendar", "clock"], selected: "calendar"))
                    .size(.automatic, minimum: 128, maximum: 260)
            ),
            portrait: .rows(
                .region("editors", title: "Editors", accepting: .document,
                        content: .group(["readme", "todo"], selected: "readme")),
                .region("bottom", title: "Bottom panel", accepting: .tool,
                        content: .group(["files", "tasks", "alerts"], selected: "tasks"))
                    .size(.automatic, minimum: 96, maximum: 240)
                    .maximizationScope()
            )
        )
    }

    /// Where the gallery is: Open workspace pushes the whole workspace onto its stack.
    let nav: Navigation
    @State private var documents = StudioDocuments.shared
    @Environment(\.window) private var window
    @Environment(\.device) private var device
    @State private var layout = Self.studioLayout()

    var body: some View {
        VStack {
            // A room too small for every panel shows one, with a choice of panels before its tabs.
            Self.workspace($layout, documents: documents, window: window, on: device.info.formFactor)
                .width(260)
                .height(220)
                .accessibilityIdentifier("studio.preview")
            Button("Open workspace") { nav.push(.workspace) }
        }
        .spacing(12)
    }

    /// Shows `notes` in `layout`: an opening the editors show is chosen, one placed elsewhere or nowhere joins the
    /// editors, and a note open nowhere opens there.
    static func show(_ notes: [StudioItem], in layout: Binding<SplitLayout<StudioItem>>) {
        let model = layout.wrappedValue
        guard let editors = model.region(named: "editors"),
              let group = model.activeGroup(for: .document) ?? model.groups(in: editors).first else { return }
        for item in notes {
            let placed = layout.wrappedValue.groups(in: editors).flatMap { layout.wrappedValue.tabs(in: $0) }
            if let shown = placed.first(where: { $0.item == item }) {
                try? layout.wrappedValue.select(shown.id)
            } else if let opened = layout.wrappedValue.openTabs.first(where: { $0.item == item }) {
                try? layout.wrappedValue.move(.tab(opened.id), to: .group(group))
            } else {
                _ = try? layout.wrappedValue.open(item, at: .group(group))
            }
        }
    }

    /// Maximizes the tab, or restores it where it stands maximized.
    static func turnMaximized(_ tab: SplitTabID, in layout: Binding<SplitLayout<StudioItem>>) throws {
        if layout.wrappedValue.isMaximized(tab) {
            try layout.wrappedValue.restore(tab)
        } else {
            try layout.wrappedValue.maximize(tab)
        }
    }

    /// The editor's panels over `layout`, with a tool and a choice for each panel's header.
    static func workspace(
        _ layout: Binding<SplitLayout<StudioItem>>, documents: StudioDocuments, window: WindowSession,
        on formFactor: FormFactor
    ) -> some View {
        let workspace = SplitWorkspace(layout) { tab in
            let described = SplitTab(tab.item.title) {
                StudioTabBody(item: tab.item, documents: documents)
            }
            if case .tool(let tool) = tab.item { return described.icon(.platform(tool.homeIcon.glyph)) }
            return described
        }
        .panelShape(.roundedRectangle(12))
        .headerSpacing(4)
        .dividerStyle(.dots)
        .panelToolbar { group in
            if case .source(let file)? = group.selected?.item {
                // A split tool: the arrow beside it holds what else saving does.
                Button("Save") { documents[file]?.save() }.icon(.platform(.save)).shows(.iconOnly).id("save")
                    .menu {
                        Button("Save all") { documents.saveAll() }
                        Button("Revert to saved") { documents[file]?.revert() }
                    }
                Button("Open beside") { try layout.wrappedValue.open(.source(file), at: .edge(of: group.id, .end)) }.icon(.platform(.splitRight)).shows(.iconOnly).id("beside")
                Button("Open preview") { try layout.wrappedValue.open(.preview(file), at: .edge(of: group.id, .end)) }.icon(.platform(.preview)).shows(.iconOnly).id("preview")
                // A setting: in the header a button that stays pressed while it
                // is on - a toolbar's form, its own unsaid - its padlock shut or
                // open as the note is, and in the panel's `…` a checked entry.
                if let document = documents[file] {
                    Toggle("Lock", isOn: document.$isLocked)
                        .icon(on: .platform(.lock), off: .platform(.unlock)).shows(.iconOnly).id("lock")
                }
            }
            if case .preview(let file)? = group.selected?.item {
                Button("Open source") { show([.source(file)], in: layout) }.icon(.platform(.edit)).shows(.iconOnly).id("source")
            }
            if group.domain == .tool {
                Button("Add Tasks") { try layout.wrappedValue.open(.tool(.tasks), at: .group(group.id)) }.icon(.platform(.add)).shows(.iconOnly).id("addTasks")
                // A link: in the header as written, and the command opening its address in the panel's `…`.
                Link("Help", address: "https://stateui.dev").id("help")
            }
            if let tab = group.selected {
                let maximized = layout.wrappedValue.isMaximized(tab.id)
                Button(maximized ? "Restore" : "Maximize") { try turnMaximized(tab.id, in: layout) }
                    .icon(.platform(maximized ? .restore : .maximize)).shows(.iconOnly)
                    .id("maximize")
            }
        }
        .emptyPanel { group in
            if group.domain == .document {
                Button("Open README.md") { try layout.wrappedValue.open(.source(17), at: .group(group.id)) }
            } else {
                Button("Open Files") { try layout.wrappedValue.open(.tool(.files), at: .group(group.id)) }
            }
        }
        .externalAddress { StudioLink.address(of: $0) }
        .onCloseRequested { request in
            // A note with words not saved asks first: save them, close without them, or keep it open.
            // A preview shows the same words: it closes whatever they hold.
            await documents.closes(request, in: layout.wrappedValue, asking: window)
        }
        .accessibilityIdentifier("studio.workspace")
        #if GTK || WINUI || UIKIT || WEB
        return workspace.dividerThickness(dividerRoom(on: formFactor))
        #else
        return workspace
        #endif
    }

    #if GTK || WINUI || UIKIT || WEB
    /// The room between the panels, which the gallery writes here: half as wide again as the platform's dots take -
    /// 4, and 6 on a phone or a tablet.
    static func dividerRoom(on formFactor: FormFactor) -> Double {
        (formFactor == .phone || formFactor == .tablet ? 6 : 4) * 1.5
    }
    #endif
    // listing: end

    var notes: (any View)? {
        Text("Each panel has its own tabs and tools. A tool tab can go to any side panel but not to the editors; while you carry a tab, the panel it would land in lights up, and so does a divider it would stand at. Moving a divider resizes only the two panels beside it. A tall window shows two panels of the same eight tabs; Maximize fills the panel's region, or the whole workspace where no region is marked. A room too small for every panel shows one, with a choice of panels before its tabs - this page's example stands in such a room; Open workspace shows the whole workspace on a page of its own. Typing in a panel makes it the one a narrow room shows. Closing a note with words not yet saved asks whether to save them. Open separately opens a note, or a panel's notes in their order, in a window of its own - its own tabs over the same words - or, where no window opens beside this one, shows them on the workspace's page. There the page's bar holds Keep layout, which remembers the panels, tabs and sizes, Restore layout, which brings them back as kept, a tab closed since included, and Reset sizes, which puts every divider back where the layout declares it; a drag of a note's words takes a phone's keyboard down.")
    }
}
