// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The choice of the tab a panel shows, standing in its header where its tabs do not fit: the shown tab's name and
/// picture, and every tab, the shown one checked. Choosing one shows it; the hand carries the shown one by it.
/// Design: docs/design/host/workspace.md#a-headers-tabs
struct SplitTabPicker: View {
    let tabs: [(title: String, selected: Bool, id: SplitTabID)]
    let icon: ImageSource?
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    var body: some View {
        let perform = perform
        let items = tabs.map { tab in
            let id = tab.id
            return Button(tab.selected ? "✓ " + tab.title : tab.title).onClicked { perform(.select(id)) }
        }
        let shown = tabs.first { $0.selected }?.title ?? ""
        let menu = icon.map { Menu(shown, icon: $0) { items } } ?? Menu(shown) { items }
        // The hand carries the tab it shows, as it carries a tab.
        return menu
            .style(.panelTabPicker)
            .accessibilityLabel(LibraryWords.inSystemLanguage.workspace.tabs + ": " + shown)
            .onPanUpdated { _ in }
    }
}
