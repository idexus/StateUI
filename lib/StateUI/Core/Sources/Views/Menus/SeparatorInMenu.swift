// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Separator {
    /// The line this separator is among a menu's entries: who it is, and nothing else written on it.
    /// Design: docs/design/views/builders.md#a-separator-among-a-menus-entries
    var menuLine: Node {
        if !node.saysOnlyWhoItIs { complain(Self.leftOutOfAMenu) }
        var line = Node(contract: MenuSeparatorContract.self)
        line.identity = node.identity
        return line
    }

    /// Whether the separator is hidden for good, `.isVisible(false)`: no line of a menu, nothing of it shown to leave
    /// out.
    var hiddenForGood: Bool { node.properties[VisualElementContract.isVisible.token] == .bool(false) }

    /// What is said, once, of a separator written in a menu with more than its id.
    static let leftOutOfAMenu =
        "A Separator in a menu is the menu's own line: what was written on it beside its id was left out"
}

extension Node {
    /// Whether the node says its type and who it is, and nothing else an author writes on a view.
    var saysOnlyWhoItIs: Bool {
        properties.isEmpty && children.isEmpty && producer == nil && split == nil && events.isEmpty
            && driven.isEmpty && motion == nil && motionDeclarations.isEmpty && watches.isEmpty
            && created.isEmpty && destroying.isEmpty && hostEvents.isEmpty && engines.isEmpty
            && programs.isEmpty && control == nil && itemIdentities == nil && shownReadings.isEmpty
            && environments.isEmpty && describedReads.isEmpty && controlStates.isEmpty
            && controlStateListeners.isEmpty && composed == nil && pageValues == nil
    }
}
