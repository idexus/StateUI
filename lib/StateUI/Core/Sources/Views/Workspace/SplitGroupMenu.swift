// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The `…` at the end of a group's header: the panel's tools - their overflow - then the group's own commands - and,
/// in its twin that stands where neither the tabs nor their button fit, every tab first.
/// Design: docs/design/host/workspace.md#a-headers-tabs
struct SplitGroupMenu: View {
    let tabs: [(title: String, selected: Bool, id: SplitTabID)]
    let commands: [(title: String, action: SplitWorkspaceAction)]
    let tools: [Node]
    /// The other panels its shown tab can move to, and those all its tabs can, each by name.
    let tabMoves: [(title: String, action: SplitWorkspaceAction)]
    let panelMoves: [(title: String, action: SplitWorkspaceAction)]
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    var body: some View {
        let perform = perform
        let shown = tabs.map { tab in
            let id = tab.id
            return MenuItem(tab.selected ? "✓ " + tab.title : tab.title).onClicked { perform(.select(id)) }
        }
        let acts = commands.map { command in
            let action = command.action
            return MenuItem(command.title).onClicked { perform(action) }
        }
        let mirrored = MenuEntries(tools.flatMap(Self.overflowEntries(of:)))
        let words = LibraryWords.inSystemLanguage.workspace
        func items(_ moves: [(title: String, action: SplitWorkspaceAction)]) -> [MenuItem]? {
            moves.isEmpty ? nil : moves.map { move in
                let action = move.action
                return MenuItem(move.title).onClicked { perform(action) }
            }
        }
        let tabTargets = items(tabMoves), panelTargets = items(panelMoves)
        return Menu(words.panelMenu) {
            if !shown.isEmpty {
                shown
                Separator()
            }
            mirrored
            acts
            if let tabTargets { Menu(words.moveTabTo) { tabTargets } }
            if let panelTargets { Menu(words.movePanelTo) { panelTargets } }
        }
        .icon(.platform(.more))
        .shows(.iconOnly)
        .style(.panelMenu)
        .showsMenuArrow(false)
    }
}

extension SplitGroupMenu {
    /// The entries standing for a panel's tool in its group's `…`, the panel's tools' overflow: a button its command; a
    /// button holding a menu a submenu under its words - its own action first where its click is its own, a line, its
    /// menu's entries - or its command alone where the menu holds nothing; a toggle its checked entry; a link its
    /// command opening its address; nothing for anything else. What names the tool and its entries stays theirs,
    /// where they stand.
    /// Design: docs/design/host/workspace.md#a-headers-tabs
    @MainActor
    static func overflowEntries(of tool: Node) -> [Node] {
        if let setting = MenuToggle(mirroring: tool) { return [setting.node] }
        if tool.type == LinkContract.nodeType { return MenuItem(mirroring: tool).map { [$0.node] } ?? [] }
        guard tool.type == ButtonContract.nodeType else { return [] }
        let held = tool.children.first { $0.type == ButtonMenuContract.nodeType }?.children ?? []
        let opensMenu = tool.menuOpening == .click
        var command = tool
        command.children.removeAll { $0.type == ButtonMenuContract.nodeType }
        let item = opensMenu ? nil : MenuItem(mirroring: command)?.node
        guard !held.isEmpty else { return item.map { [$0] } ?? [] }

        var opener = tool
        opener.events = [:]
        let submenu = Menu.entry(of: opener)
        guard !submenu.hidden, !submenu.wordless, opensMenu || item != nil else { return [] }
        var made = submenu.made
        made.children = (item.map { [$0, Node(contract: MenuSeparatorContract.self)] } ?? []) + held.map(apart)
        return [apart(made)]
    }

    /// `entry` - one of a tool's, or the submenu standing for it - in the `…`: who it is by its place there, its
    /// shortcut and its name for automation left where the tool stands; its own entries alike.
    private static func apart(_ entry: Node) -> Node {
        var node = entry
        node.identity = nil
        node.properties[ShortcutElementContract.keyboardShortcut.token] = nil
        node.properties[AutomationElementContract.accessibilityIdentifier.token] = nil
        node.children = node.children.map(apart)
        return node
    }
}

extension MenuToggle {
    /// The entry standing for a toggle elsewhere - a panel's tool in its group's `…`: its words and its value, the
    /// state driving it read as the entry is described and written by a choice; nil for a toggle not shown, with no
    /// words or a state the entry cannot turn, and for any other view.
    /// Design: docs/design/host/workspace.md#a-headers-tabs
    @MainActor
    init?(mirroring toggle: Node) {
        guard toggle.type == ToggleContract.nodeType else { return nil }
        let fresh = Node(contract: MenuToggleContract.self)
        let made = Toggle.entry(of: toggle, on: fresh)
        let turns = toggle.driven[ToggleElementContract.isOn.token].map { $0.current != nil && $0.write != nil } ?? true
        guard !made.hidden, !made.wordless, turns else { return nil }
        node = made.made
        node.identity = fresh.identity
        node.properties[ShortcutElementContract.keyboardShortcut.token] = nil
        node.properties[AutomationElementContract.accessibilityIdentifier.token] = nil
        node.created = []
        node.destroying = []
        node.watches = []
    }
}

extension MenuItem {
    /// The entry standing for a button or a link elsewhere - a panel's tool in its group's `…`: the menu's command
    /// for it, what a menu cannot honor dropped with nothing said; nil for one not shown, with no words or a link with
    /// no address it can read, and for any other view.
    /// Design: docs/design/views/builders.md#a-button-in-a-menu
    @MainActor
    init?(mirroring tool: Node) {
        let fresh = Node(contract: MenuItemContract.self)
        let made: Projection
        switch tool.type {
        case ButtonContract.nodeType: made = Button.entry(of: tool, on: fresh)
        case LinkContract.nodeType: made = Link.entry(of: tool, on: fresh)
        default: return nil
        }
        guard !made.hidden, !made.wordless, tool.type != LinkContract.nodeType || Link.opens(tool) else { return nil }
        node = made.made
        // What names the tool - its id, its shortcut, its name for automation - stays the tool's, where it stands;
        // the entry is who it is by its place in the menu.
        node.identity = fresh.identity
        node.properties[ShortcutElementContract.keyboardShortcut.token] = nil
        node.properties[AutomationElementContract.accessibilityIdentifier.token] = nil
        // Its creation, its leaving and its watches are the tool's, heard where it stands, never twice.
        node.created = []
        node.destroying = []
        node.watches = []
    }
}
