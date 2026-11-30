// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The top of one group's panel: its tabs' titles, the selected one emphasized, or its region's title while empty.
struct SplitGroupHeader: View {
    let titles: [(title: String, selected: Bool)]
    let placeholder: String

    var body: some View {
        var row = Stack(.horizontal)
        row.node.children = titles.isEmpty
            ? [Text(placeholder).opacity(0.6).node]
            : titles.map { Text($0.title).fontWeight($0.selected ? .semibold : .regular).opacity($0.selected ? 1 : 0.6).node }
        return row.spacing(12).padding(horizontal: 8, vertical: 6)
    }
}
