// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The strip at the top of one group's panel, under its tabs; while the group is empty it names the group's region.
/// The hand carries the whole group from here.
struct SplitGroupHeader: View {
    let placeholder: String
    /// The group's name - its region and the tab it shows - as a screen reader says it.
    let name: String

    var body: some View {
        var row = Stack(.horizontal)
        if !placeholder.isEmpty { row.node.children = [Text(placeholder).maximumLines(1).opacity(0.6).node] }
        return row.padding(horizontal: 10, vertical: 5).verticalAlignment(.center).onPanUpdated { _ in }
            .accessibilityLabel(name)
    }
}
