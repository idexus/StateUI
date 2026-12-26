import StateUI

/// The local toolbar and the panel menu use the same commands and note bindings.
struct DeskTools: View {
    let session: DeskSession
    let panel: DeskNode
    @Environment(\.window) private var window
    @Environment(\.application) private var application

    private var item: DeskItem? { panel.selected.flatMap { session.layout.openings[$0] } }

    var body: some View {
        Toolbar {
            if case .source(let file) = item {
                save(file)
                lock(file)
                beside(file)
                preview(file)
            }
            if case .preview(let file) = item { source(file) }
            if panel.region != .editors {
                addTasks
                help
            }
            if panel.selected != nil { maximize(byKey: true) }
        }
        .barButtonStyle(.plain)
        .barBackground(.transparent)
    }

    private func lock(_ file: NoteFile) -> Toggle {
        let note = session.documents[file]
        return Toggle(isOn: note.$locked) { Label(session.word(.lock), icon: note.locked ? .lock : .unlock) }
    }
    // The bar's Save takes ⌘S: the panel holding the keyboard saves its own note.
    private func save(_ file: NoteFile) -> Button {
        Button {
            session.documents[file].save()
        } label: {
            Label(session.word(.save), icon: .save)
        }
        .keyboardShortcut("s")
        .menu {
            fileActions(file)
        }
    }
    @MenuBuilder private func fileActions(_ file: NoteFile) -> MenuEntries {
        Button(session.word(.saveAll)) { session.documents.saveAll() }
        Button(session.word(.revert)) { session.documents[file].revert() }
    }

    private func beside(_ file: NoteFile) -> Button {
        Button {
            session.edit { $0.open(.source(file), at: .edge(panel.id, .end)) }
        } label: {
            Label(session.word(.beside), icon: .splitRight)
        }
    }
    private func preview(_ file: NoteFile) -> Button {
        Button {
            session.edit { $0.open(.preview(file), at: .edge(panel.id, .end)) }
        } label: {
            Label(session.word(.preview), icon: .preview)
        }
    }
    private func source(_ file: NoteFile) -> Button {
        Button {
            if let address = StudioAddress([.source(file)], selected: 0) { session.edit { address.show(in: &$0) } }
        } label: {
            Label(session.word(.source), icon: .edit)
        }
    }
    private var addTasks: Button {
        Button {
            session.edit { $0.open(.tool(.tasks), at: .panel(panel.id)) }
        } label: {
            Label(session.word(.addTasks), icon: .add)
        }
    }
    private var help: Link { Link(session.word(.help), address: "https://stateui.dev") }
    /// Maximize, or a maximized panel's Restore - which takes Escape, the way back to the whole desk, where it
    /// states its key (`byKey`).
    private func maximize(byKey: Bool) -> Button {
        let on = session.layout.current.maximized.values.contains(panel.id)
        let button = Button {
            session.edit { $0.maximize(panel.id) }
        } label: {
            Label(on ? session.word(.restore) : session.word(.maximize), icon: on ? .restore : .maximize)
        }
        return on && byKey ? button.keyboardShortcut(.escape, modifiers: []) : button
    }

    /// The panel menu: its tabs where the header lists none, and the bar's commands. Its Save takes ⌘S and a
    /// maximized panel's Restore Escape only while the bar is folded into it (`statesKeys`), so a panel always states
    /// each key once.
    func menu(listingTabs: Bool, statesKeys: Bool) -> Menu {
        Menu {
            if listingTabs, !panel.tabs.isEmpty {
                Menu(session.word(.tabs)) {
                    panel.tabs.compactMap { id -> Button? in
                        guard let item = session.layout.openings[id] else { return nil }
                        return Button(session.title(item)) { session.edit { $0.select(id) } }
                    }
                }
            }
            if case .source(let file) = item {
                Menu(session.word(.save)) {
                    if statesKeys {
                        Button(session.word(.save)) { session.documents[file].save() }.keyboardShortcut("s")
                    } else {
                        Button(session.word(.save)) { session.documents[file].save() }
                    }
                    fileActions(file)
                }
                lock(file)
                beside(file)
                preview(file)
            }
            if case .preview(let file) = item { source(file) }
            if panel.region != .editors {
                addTasks
                help
            }
            if panel.selected != nil { maximize(byKey: statesKeys) }
            Separator()
            splits
            moves
            openingWindows
            Separator()
            closing
        } label: {
            Label(session.word(.menu), icon: .more)
        }
        .panelMenuFace()
    }

    private var splits: [Button] {
        [
            Button {
                session.edit { $0.split(panel.id, toward: .end) }
            } label: {
                Label(session.word(.right), icon: .splitRight)
            },
            Button {
                session.edit { $0.split(panel.id, toward: .bottom) }
            } label: {
                Label(session.word(.down), icon: .splitDown)
            },
        ]
    }

    private var moves: [Menu] {
        guard let tab = panel.selected else { return [] }
        let others = session.layout.current.groups.filter {
            $0.id != panel.id && ($0.region == .editors) == (panel.region == .editors)
        }
        guard !others.isEmpty else { return [] }
        return [
            move(session.word(.moveTab), .opening(tab), among: others),
            move(session.word(.movePanel), .panel(panel.id), among: others),
        ]
    }

    private var openingWindows: [Button] {
        var buttons: [Button] = []
        if let tab = panel.selected, let address = StudioAddress(source: .opening(tab), layout: session.layout) {
            buttons.append(separately(session.word(.separately), address: address))
        }
        if panel.tabs.count > 1, let address = StudioAddress(source: .panel(panel.id), layout: session.layout) {
            buttons.append(separately(session.word(.panelSeparately), address: address))
        }
        return buttons
    }

    private var closing: [Button] {
        var buttons: [Button] = []
        if let tab = panel.selected { buttons.append(close(session.word(.closeTab), .opening(tab))) }
        buttons.append(close(session.word(.closePanel), .panel(panel.id)))
        return buttons
    }

    private func move(_ title: String, _ source: DeskSource, among groups: [DeskNode]) -> Menu {
        Menu {
            groups.map { group in
                Button(session.name(group)) { session.edit { _ = $0.move(source, to: .panel(group.id)) } }
            }
        } label: {
            Label(title, icon: .move)
        }
    }
    private func close(_ title: String, _ source: DeskSource) -> Button {
        Button(policy: .ignoreWhileRunning) {
            await session.askToClose(source, window: window)
        } label: {
            Label(title, icon: .close)
        }
    }
    private func separately(_ title: String, address: StudioAddress) -> Button {
        Button(policy: .ignoreWhileRunning) {
            try await session.open(address, with: application)
        } label: {
            Label(title, icon: .newWindow)
        }
    }
}

extension Menu {
    func panelMenuFace() -> Menu {
        shows(.iconOnly).showsMenuArrow(false)
            .background(.transparent).lineWidth(0)
            .padding(4).minimumWidth(32).minimumHeight(32)
    }
}
