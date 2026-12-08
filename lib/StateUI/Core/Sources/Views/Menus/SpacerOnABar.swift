// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension Spacer {
    /// The room this spacer is on a bar, standing in a group of its own: who it is and the width it states - the
    /// bar's fixed space - and nothing else written on it; shown from a state, its group goes with it.
    /// Design: docs/design/views/builders.md#a-spacer-on-a-bar
    var barSpace: [Node] {
        guard !node.isHiddenForGood else { return [] }
        var written = node
        let shown = written.taking(VisualElementContract.isVisible.token)
        let width = written.properties.removeValue(forKey: VisualElementContract.width.token)
        if !written.saysOnlyWhoItIs { complain(Self.leftOutOfABar) }
        var space = Node(contract: ToolbarSpacerContract.self)
        space.identity = node.identity
        space.properties[ToolbarSpacerContract.width.token] = width
        return space.aloneOnABar(shown: shown)
    }

    /// What is said, once, of a spacer written on a bar with more than its id and its width.
    static let leftOutOfABar =
        "A Spacer on a bar is the bar's own room: what was written on it beside its id and its width was left out"
}

extension Node {
    /// This entry of a bar in a group of its own, which a state showing the entry shows instead.
    func aloneOnABar(shown: StateAttachment?) -> [Node] {
        var group = Node(contract: ToolbarGroupContract.self)
        group.write(ToolbarGroupContract.standsAlone, true)
        group.driven[VisualElementContract.isVisible.token] = shown
        group.children = [self]
        return [group]
    }

    /// The state driving `key` taken off this node, and the value written for it with it.
    mutating func taking(_ key: PropertyKey) -> StateAttachment? {
        let shown = driven.removeValue(forKey: key)
        if shown != nil { properties[key] = nil }
        return shown
    }
}
