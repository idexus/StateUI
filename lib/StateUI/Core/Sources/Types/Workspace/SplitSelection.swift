// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What one source of a workspace holds as the user points at it: the tab or panel, and its tabs in the order they
/// stand. A workspace's `externalAddress` makes the address that opens the same items elsewhere.
///
///     .externalAddress { selection in
///         selection.single.map { "notes://note/\($0.number)" }
///     }
public struct SplitSelection<Item: SplitItem> {
    /// The tab or the panel pointed at.
    public let source: SplitSource

    /// Its tabs, in the order they stand.
    public let tabs: [SplitTabContext<Item>]

    /// The one item of a selection of one tab; nil for several.
    public var single: Item? { tabs.count == 1 ? tabs[0].item : nil }

    /// Its panels' tabs, each panel's selection and the slots between them, by tab.
    let shape: SplitBookmark<SplitTabID>?

    /// The bookmark naming each tab by the resource `resource` gives for its item: the panels' order and selections,
    /// and the slots between them. Nil for a selection holding no tab, or one holding a tab given no resource.
    public func bookmark<Resource>(mapping resource: (Item) -> Resource?) -> SplitBookmark<Resource>? {
        let items = Dictionary(tabs.map { ($0.id, $0.item) }, uniquingKeysWith: { first, _ in first })
        return shape?.map { items[$0].flatMap(resource) }
    }
}

extension SplitLayout {
    /// What `source` holds now, in the order its tabs stand; nil where it stands nowhere in the tree shown.
    func selection(of source: SplitSource) -> SplitSelection<Item>? {
        guard let ticket = closeTicket(for: source) else { return nil }
        let contexts = Dictionary(uniqueKeysWithValues: openTabs.map { ($0.id, $0) })
        return SplitSelection(source: source, tabs: ticket.tabs.compactMap { contexts[$0] }, shape: bookmark(of: source))
    }
}
