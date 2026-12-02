// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The `…` at the end of a group's header: the panel's tools that are buttons, then the group's own commands - and,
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
        let mirrored = tools.compactMap(MenuItem.init(mirroring:))
        let words = LibraryWords.inSystemLanguage.workspace
        func items(_ moves: [(title: String, action: SplitWorkspaceAction)]) -> [MenuItem]? {
            moves.isEmpty ? nil : moves.map { move in
                let action = move.action
                return MenuItem(move.title).onClicked { perform(action) }
            }
        }
        let tabTargets = items(tabMoves), panelTargets = items(panelMoves)
        return Button(words.panelMenu)
            .icon(.platform(.more))
            .showsText(false)
            .style(.panelMenu)
            .showsMenuArrow(false)
            .menu {
                if !shown.isEmpty {
                    shown
                    MenuSeparator()
                }
                mirrored
                acts
                if let tabTargets { Menu(words.moveTabTo) { tabTargets } }
                if let panelTargets { Menu(words.movePanelTo) { panelTargets } }
            }
    }
}
