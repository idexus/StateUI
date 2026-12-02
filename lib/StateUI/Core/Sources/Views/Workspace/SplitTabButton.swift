// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One tab in its group's header: its icon and title, emphasized while selected. A tap selects it; the hand can
/// carry it to another place in the workspace.
struct SplitTabButton: View {
    let title: String
    let icon: ImageSource?
    let selected: Bool
    /// Its place among its panel's tabs, from one, and how many they are; nought for a tab no panel holds.
    let position: Int
    let count: Int
    let tab: SplitTabID
    let perform: @MainActor (SplitWorkspaceAction) -> Void

    /// What a screen reader says of it beside its title: chosen or not, and its place among its panel's tabs.
    private var spoken: String {
        let words = LibraryWords.inSystemLanguage.workspace
        return [selected ? words.selected : "", count > 0 ? words.tab(position, of: count) : ""]
            .filter { !$0.isEmpty }.joined(separator: ", ")
    }

    var body: some View {
        var row = Stack(.horizontal)
        var parts: [Node] = []
        // Its look is its keys' styles - the library's until the application files its own - the shown tab's apart.
        if let icon { parts.append(Image(icon).style(.panelTabIcon).verticalAlignment(.center).node) }
        parts.append(Text(title).maximumLines(1).style(selected ? .panelSelectedTabTitle : .panelTabTitle)
            .verticalAlignment(.center).node)
        row.node.children = parts
        return row
            .style(selected ? .panelSelectedTab : .panelTab)
            .spacing(6)
            .onTapped { [perform, tab] in perform(.select(tab)) }
            .onPanUpdated { _ in }
            .accessibilityRole(.button)
            .accessibilityLabel(title)
            .accessibilityValue(spoken)
    }
}
