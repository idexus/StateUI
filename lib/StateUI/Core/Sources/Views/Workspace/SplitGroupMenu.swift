// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The `…` at the end of a group's header: every tab of the group, the panel's tools that are buttons, then the
/// group's own commands. It stays shown while the header has no room for every tab or tool.
struct SplitGroupMenu: View {
    let tabs: [(title: String, selected: Bool, id: SplitTabID)]
    let commands: [(title: String, action: SplitWorkspaceAction)]
    let tools: [Node]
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
        return Button(LibraryWords.inSystemLanguage.workspace.panelMenu)
            .icon(.platform(.more))
            .showsText(false)
            .style(.platform)
            .menu {
                shown
                MenuSeparator()
                mirrored
                acts
            }
    }
}
