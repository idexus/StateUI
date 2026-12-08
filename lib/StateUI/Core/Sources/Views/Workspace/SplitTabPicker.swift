// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The choice of the tab a panel shows, standing in its header where its tabs do not fit: the shown tab's name and
/// picture, and every tab, the shown one checked. Choosing one shows it; the hand carries the shown one by it.
/// Design: docs/design/host/workspace.md#a-headers-tabs
struct SplitTabPicker: View {
    /// One tab as both lists of them name it: its words, its picture, whether it is the one shown.
    struct Entry {
        let title: String
        let icon: ImageSource?
        let selected: Bool
        let id: SplitTabID
    }

    let tabs: [Entry]
    let icon: ImageSource?
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    var body: some View {
        let items = Self.entries(tabs, perform: perform)
        let shown = tabs.first { $0.selected }?.title ?? ""
        let menu = icon.map { Menu(shown) { items }.icon($0) } ?? Menu(shown) { items }
        // The hand carries the tab it shows, as it carries a tab.
        return menu
            .style(.panelTabPicker)
            .accessibilityLabel(LibraryWords.inSystemLanguage.workspace.tabs + ": " + shown)
            .onPanUpdated { _ in }
    }

    /// Each tab's entry - its words, the shown one checked, and its picture - choosing it: alike in the button
    /// choosing a tab and in the `…` listing them.
    static func entries(_ tabs: [Entry], perform: @escaping @MainActor (SplitWorkspaceAction) -> Void) -> [MenuItem] {
        tabs.map { tab in
            let id = tab.id
            let item = MenuItem(tab.selected ? "✓ " + tab.title : tab.title).onClicked { perform(.select(id)) }
            return tab.icon.map { item.icon($0) } ?? item
        }
    }
}
