// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The choice of the panel a workspace too narrow for every panel shows, at the start of that panel's header: every
/// group by its region and the tab it shows, the one shown checked. Choosing one shows it, empty or not.
/// Design: docs/design/host/workspace.md#a-narrow-room
struct SplitGroupPicker: View {
    let groups: [(title: String, active: Bool, id: SplitNodeID)]
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    var body: some View {
        let perform = perform
        let items = groups.map { group in
            let id = group.id
            return Button(group.active ? "✓ " + group.title : group.title) { perform(.activate(id)) }
        }
        return Menu(LibraryWords.inSystemLanguage.workspace.groups) { items }
            .icon(.platform(.menu))
            .shows(.iconOnly)
            .style(.panelPicker)
    }
}
