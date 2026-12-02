// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    var index: SplitIndex { SplitIndex(nodes: nodes, roots: roots) }

    func parent(of node: SplitNodeID) -> SplitNodeID? { index.parents[node] }
    func region(of node: SplitNodeID) -> SplitRegionID? { index.regions[node] }
    func group(of tab: SplitTabID) -> SplitNodeID? { index.groups[tab] }

    func nodeIDs(under root: SplitNodeID) -> [SplitNodeID] {
        var result: [SplitNodeID] = []
        var pending = [root]
        while let id = pending.popLast(), let node = nodes[id] {
            result.append(id)
            if case let .branch(_, children) = node { pending.append(contentsOf: children.reversed()) }
        }
        return result
    }

    /// All openings in the order they were opened. Moving a tab preserves its place in this collection.
    public var openTabs: [SplitTabContext<Item>] {
        let locations = index
        return tabOrder.map { tab in
            let group = locations.groups[tab]
            return context(tab, group: group, region: group.flatMap { locations.regions[$0] })
        }
    }

    /// The groups in a region in tree order. A group that is waiting for its first tab also appears here.
    public func groups(in region: SplitRegionID) -> [SplitNodeID] {
        guard let root = roots[region] else { return [] }
        return nodeIDs(under: root).filter { if case .group = nodes[$0] { true } else { false } }
    }

    /// The group and branch identities in the region's current tree.
    public func tree(in region: SplitRegionID) -> SplitTreeView? {
        guard let root = roots[region] else { return nil }
        return tree(under: root)
    }

    /// The regions shown and the branches between them. No edit changes it; each arrangement has its own.
    public var regionTree: SplitRegionTreeView { regionTree(under: skeletonRoot) }

    private func regionTree(under id: SplitNodeID) -> SplitRegionTreeView {
        switch skeleton[id] {
        case .region(let region): return .region(region)
        case let .branch(axis, children): return .branch(id, axis, children.map { regionTree(under: $0) })
        case nil: preconditionFailure("Workspace region arrangement refers to an unknown slot.")
        }
    }

    private func tree(under id: SplitNodeID) -> SplitTreeView {
        switch nodes[id] {
        case .group: return .group(id)
        case let .branch(axis, children): return .branch(id, axis, children.map { tree(under: $0) })
        case nil: preconditionFailure("Workspace tree refers to an unknown node.")
        }
    }

    /// The openings in a group in tab order. An empty or unknown group yields an empty array.
    public func tabs(in group: SplitNodeID) -> [SplitTabContext<Item>] {
        guard case let .group(tabs, _) = nodes[group] else { return [] }
        let region = region(of: group)
        return tabs.map { context($0, group: group, region: region) }
    }

    private func context(_ tab: SplitTabID, group: SplitNodeID?, region: SplitRegionID?) -> SplitTabContext<Item> {
        guard let item = items[tab] else { preconditionFailure("Workspace tree refers to an unknown tab.") }
        return SplitTabContext(id: tab, item: item, group: group, region: region)
    }

    /// The selected tab in a group, or nil if it is empty or unknown.
    public func selected(in group: SplitNodeID) -> SplitTabID? {
        guard case let .group(_, selected) = nodes[group] else { return nil }
        return selected
    }

    /// The most recently active group accepting this domain, initially its first group in tree order.
    public func activeGroup(for domain: Item.Domain) -> SplitNodeID? { activeGroups[domain] }
}
