// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The `…` at the end of a group's header, in sections a line apart: the panel's tools - their overflow - then the
/// group's own commands - the split, opening apart and moving, closing - each with its picture; and, in its twin that
/// stands where neither the tabs nor their button fit, every tab first.
/// Design: docs/design/host/workspace.md#a-headers-tabs
struct SplitGroupMenu: View {
    /// One of the group's own commands: its words, its picture and what it does.
    struct Command {
        let title: String
        let icon: PlatformIcon
        let action: SplitWorkspaceAction
    }

    let tabs: [SplitTabPicker.Entry]
    let tools: [Node]
    /// The split, opening apart, and closing: each a section of the group's commands.
    let layout: [Command]
    let apart: [Command]
    let closing: [Command]
    /// The other panels its shown tab can move to, and those all its tabs can, each by name.
    let tabMoves: [(title: String, action: SplitWorkspaceAction)]
    let panelMoves: [(title: String, action: SplitWorkspaceAction)]
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    var body: some View {
        let perform = perform
        let words = LibraryWords.inSystemLanguage.workspace
        func entry(_ command: Command) -> Node {
            let action = command.action
            return MenuItem(command.title).icon(.platform(command.icon)).onClicked { perform(action) }.node
        }
        func moving(_ title: String, _ moves: [(title: String, action: SplitWorkspaceAction)]) -> Node? {
            guard !moves.isEmpty else { return nil }
            let targets = moves.map { move in
                let action = move.action
                return MenuItem(move.title).onClicked { perform(action) }
            }
            let submenu = Menu.submenu(Menu(title) { targets }.icon(.platform(.move)))
            return submenu.refused ? nil : submenu.made
        }
        let sections: [[Node]] = [
            SplitTabPicker.entries(tabs, perform: perform).map(\.node),
            tools.flatMap(Self.overflowEntries(of:)),
            layout.map(entry),
            apart.map(entry) + [moving(words.moveTabTo, tabMoves), moving(words.movePanelTo, panelMoves)].compactMap { $0 },
            closing.map(entry),
        ]
        return Menu(words.panelMenu) { MenuEntries(Self.lined(sections)) }
            .icon(.platform(.more))
            .shows(.iconOnly)
            .style(.panelMenu)
            .showsMenuArrow(false)
    }

    /// `sections` one after another, a line between two holding entries and nowhere else: never first, never last,
    /// never beside another.
    static func lined(_ sections: [[Node]]) -> [Node] {
        sections.filter { !$0.isEmpty }.enumerated().flatMap { place, section in
            (place == 0 ? [] : [Node(contract: MenuSeparatorContract.self)]) + section
        }
    }
}

extension SplitGroupMenu {
    /// The entries standing for a panel's tool in its group's `…`, the panel's tools' overflow: a button its command; a
    /// button holding a menu a submenu under its words - its own action first where its click is its own, a line, its
    /// menu's entries - or its command alone where the menu holds nothing; a toggle its checked entry; a link its
    /// command opening its address; a picker its options as one group, the selected one checked; nothing for anything
    /// else. What names the tool and its entries stays theirs,
    /// where they stand.
    /// Design: docs/design/host/workspace.md#a-headers-tabs
    @MainActor
    static func overflowEntries(of tool: Node) -> [Node] {
        if tool.type == SearchFieldContract.nodeType {
            complain(searchOutOfTheMenu)
            return []
        }
        if let setting = MenuToggle(mirroring: tool) { return [setting.node] }
        if tool.type == LinkContract.nodeType { return MenuItem(mirroring: tool).map { [$0.node] } ?? [] }
        if tool.type == PickerContract.nodeType {
            let group = Picker.menuGroup(of: tool, version: nil, saying: false)
            return group.refused ? [] : [apart(group.made)]
        }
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

    /// What is said, once, of a search field among a panel's tools: no menu holds a field.
    static let searchOutOfTheMenu = "A panel's header gives its tools up to its … as its room narrows, and no menu "
        + "holds a SearchField: then it stands nowhere"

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
