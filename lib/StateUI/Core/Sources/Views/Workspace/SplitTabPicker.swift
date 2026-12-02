// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The choice of the tab a panel shows, standing in its header where its tabs do not fit: the shown tab's name and
/// picture, and every tab, the shown one checked. Choosing one shows it.
/// Design: docs/design/host/workspace.md#a-headers-tabs
struct SplitTabPicker: View {
    let tabs: [(title: String, selected: Bool, id: SplitTabID)]
    let icon: ImageSource?
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    var body: some View {
        let perform = perform
        let items = tabs.map { tab in
            let id = tab.id
            return MenuItem(tab.selected ? "✓ " + tab.title : tab.title).onClicked { perform(.select(id)) }
        }
        let shown = tabs.first { $0.selected }?.title ?? ""
        let button = Button(shown)
        return (icon.map { button.icon($0) } ?? button)
            .style(.panelTabPicker)
            .accessibilityLabel(LibraryWords.inSystemLanguage.workspace.tabs + ": " + shown)
            .menu { items }
    }
}
