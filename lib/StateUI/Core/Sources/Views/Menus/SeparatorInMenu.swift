// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Separator {
    /// The line this separator is among a menu's entries: who it is, and nothing else written on it.
    /// Design: docs/design/views/builders.md#a-separator-among-a-menus-entries
    var menuLine: Node {
        let key = VisualElementContract.isVisible.token
        var written = node
        let shown = written.driven.removeValue(forKey: key)
        if shown != nil { written.properties[key] = nil }
        if !written.saysOnlyWhoItIs { complain(Self.leftOutOfAMenu) }
        var line = Node(contract: MenuSeparatorContract.self)
        line.identity = node.identity
        // Shown from a state, the line goes with it, read by the menu holding it.
        line.driven[key] = shown
        return line
    }

    /// Whether the separator is hidden for good, `.isVisible(false)` with no state written after it: no line of a
    /// menu, nothing of it shown to leave out.
    var hiddenForGood: Bool { node.isHiddenForGood }

    /// What is said, once, of a separator written in a menu with more than its id.
    static let leftOutOfAMenu =
        "A Separator in a menu is the menu's own line: what was written on it beside its id was left out"
}

extension Node {
    /// Whether the node is hidden for good, `.isVisible(false)` with no state written after it.
    var isHiddenForGood: Bool {
        driven[VisualElementContract.isVisible.token] == nil
            && properties[VisualElementContract.isVisible.token] == .bool(false)
    }

    /// Whether the node says its type and who it is, and nothing else an author writes on a view.
    var saysOnlyWhoItIs: Bool {
        properties.isEmpty && children.isEmpty && producer == nil && split == nil && events.isEmpty
            && localDrop == nil && frameRequest == nil && identityKeys == nil && !parksScopedViews && !wrapsPageContent
            && driven.isEmpty && motion == nil && motionDeclarations.isEmpty && watches.isEmpty
            && created.isEmpty && destroying.isEmpty && hostEvents.isEmpty && engines.isEmpty
            && programs.isEmpty && control == nil && itemIdentities == nil && shownReadings.isEmpty
            && environments.isEmpty && describedReads.isEmpty && controlStates.isEmpty
            && controlStateListeners.isEmpty && composed == nil && pageValues == nil && valueNumbers == nil
    }
}
