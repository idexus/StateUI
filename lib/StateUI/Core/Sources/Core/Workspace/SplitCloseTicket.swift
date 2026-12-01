// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a close asked of one layout covers, kept while the application answers: the layout's instance, the
/// arrangement it was asked in, the source, the group a tab stood in and the tabs it would close. An answer closes
/// only what still stands so in that arrangement, whichever the room shows by then.
/// Design: docs/design/core/workspace.md#a-close-asked
struct SplitCloseTicket: Equatable {
    let instance: UInt64
    let variant: SplitVariant
    let source: SplitSource
    let group: SplitNodeID
    let tabs: [SplitTabID]
}

extension SplitLayout {
    /// The ticket a close of `source` takes now; nil where the source stands nowhere in the tree shown.
    func closeTicket(for source: SplitSource) -> SplitCloseTicket? {
        switch source {
        case .tab(let tab):
            guard let group = group(of: tab) else { return nil }
            return SplitCloseTicket(instance: instance.number, variant: variant, source: source, group: group, tabs: [tab])
        case .node(let node):
            guard nodes[node] != nil else { return nil }
            let tabs = nodeIDs(under: node).flatMap { tabIDs(in: $0) }
            return SplitCloseTicket(instance: instance.number, variant: variant, source: source, group: node, tabs: tabs)
        }
    }

    /// Closes what `ticket` covers where it still stands as it did: the same layout, the tab in the same group, the
    /// group holding the same tabs, in the arrangement it was asked in - a turn since shows the other, which stays
    /// shown. Anything else changes nothing.
    mutating func close(_ ticket: SplitCloseTicket) throws {
        guard ticket.instance == instance.number else { return }
        let turned = ticket.variant != variant && other != nil
        if turned { swapVariant() }
        defer { if turned { swapVariant() } }
        guard closeTicket(for: ticket.source) == ticket else { return }
        try close(ticket.source)
    }
}

/// Which layout a value is: given as a declaration makes one or `unarchive` takes an archive back, kept by every copy an
/// edit works on. Two layouts are equal whatever instance each is; a late answer compares the numbers.
struct SplitLayoutInstance: Equatable {
    let number = UInt64.random(in: 1...UInt64.max)

    static func == (_: Self, _: Self) -> Bool { true }
}
