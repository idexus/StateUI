// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    /// Opens what `bookmark` names in `region`, each resource as a new tab of the item `resolving` gives for it: in
    /// place of the region's one empty group, else beside the groups it holds, toward their end. Every resource is
    /// resolved and checked against the region's domain before anything opens; one given no item throws
    /// `SplitEditError.unknownResource`, one of another domain `.incompatibleDomain`, a region nested more than 64
    /// levels deep by it `.tooDeep`, and the layout stays as it was.
    /// Answers the new tabs, group after group.
    /// Design: docs/design/core/workspace.md#a-bookmark
    @discardableResult
    public mutating func open<Resource>(_ bookmark: SplitBookmark<Resource>, in region: SplitRegionID,
                                        resolving item: (Resource) -> Item?) throws -> [SplitTabID] {
        guard roots[region] != nil, let domain = regionDomains[region] else { throw SplitEditError.missingTarget }
        let resolved = bookmark.resources.compactMap(item)
        guard resolved.count == bookmark.resources.count else { throw SplitEditError.unknownResource }
        guard resolved.allSatisfy({ $0.splitDomain == domain }) else { throw SplitEditError.incompatibleDomain }
        return try apply { draft in
            var items = resolved[...], opened: [SplitTabID] = [], groups: [SplitNodeID] = []
            let root = draft.build(bookmark.root, items: &items, opened: &opened, groups: &groups)
            try draft.insertNode(root, at: .regionEdge(region, .end))
            if let first = groups.first { draft.setActiveGroup(first, in: region) }
            draft.placeAside(opened, selected: groups.first.flatMap(draft.selected(in:)) ?? opened.first, in: region)
            return (opened, true)
        }
    }

    /// Makes the groups and branches of `part`, a new tab for each of its resources taking the next of `items`, and
    /// answers its top node.
    private mutating func build<Resource>(_ part: SplitBookmark<Resource>.Part, items: inout ArraySlice<Item>,
                                          opened: inout [SplitTabID], groups: inout [SplitNodeID]) -> SplitNodeID {
        let node: SplitNodeID
        if let resources = part.tabs {
            let tabs = resources.map { _ in
                let tab = allocateTab()
                self.items[tab] = items.removeFirst()
                tabOrder.append(tab)
                return tab
            }
            opened += tabs
            node = makeGroup(tabs: tabs)
            nodes[node] = .group(tabs, selected: part.selected.map { tabs[$0] })
            groups.append(node)
        } else {
            let children = (part.children ?? []).map { build($0, items: &items, opened: &opened, groups: &groups) }
            node = allocateNode()
            nodes[node] = .branch(part.axis.flatMap(Orientation.init(archived:)) ?? .horizontal, children)
            if let share = part.slack, share > 0 { slack[node] = share }
        }
        sizes[node] = part.size.flatMap(SplitLayoutSize.init(archived:)) ?? SplitLayoutSize()
        return node
    }

    /// The bookmark of what `source` holds by tab: a tab alone, or a group or branch with its sizes; nil for one
    /// holding no tab.
    func bookmark(of source: SplitSource) -> SplitBookmark<SplitTabID>? {
        func part(_ node: SplitNodeID, sized: Bool) -> SplitBookmark<SplitTabID>.Part? {
            let size = sized ? sizes[node].map(SplitSize.init) : nil
            switch nodes[node] {
            case let .group(tabs, selected)?:
                return .init(tabs: tabs, selected: selected.flatMap(tabs.firstIndex), size: size)
            case let .branch(axis, children)?:
                let parts = children.compactMap { part($0, sized: true) }
                return .init(axis: axis.archived, children: parts, size: size, slack: slack[node])
            case nil:
                return nil
            }
        }
        switch source {
        case .tab(let tab):
            return group(of: tab) == nil ? nil : SplitBookmark(single: tab)
        case .node(let node):
            return part(node, sized: false).flatMap(SplitBookmark.init)
        }
    }
}
