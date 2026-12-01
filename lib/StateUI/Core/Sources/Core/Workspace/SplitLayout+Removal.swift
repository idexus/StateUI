// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    mutating func makeGroup(tabs: [SplitTabID]) -> SplitNodeID {
        let group = allocateNode()
        nodes[group] = .group(tabs, selected: tabs.first)
        sizes[group] = SplitLayoutSize()
        return group
    }

    mutating func removeTab(_ tab: SplitTabID, from group: SplitNodeID) {
        guard case var .group(tabs, selected) = nodes[group], let position = tabs.firstIndex(of: tab) else {
            preconditionFailure("Cannot remove a tab outside its group.")
        }
        tabs.remove(at: position)
        if selected == tab { selected = tabs.dropFirst(position).first ?? tabs.last }
        nodes[group] = .group(tabs, selected: selected)
    }

    mutating func pruneEmptyGroup(_ group: SplitNodeID, in region: SplitRegionID) {
        guard roots[region] != group, case let .group(tabs, _) = nodes[group], tabs.isEmpty else { return }
        detachNode(group, from: region)
        nodes.removeValue(forKey: group)
        sizes.removeValue(forKey: group)
    }

    mutating func detachNode(_ node: SplitNodeID, from region: SplitRegionID) {
        if roots[region] == node {
            let replacement = makeGroup(tabs: [])
            sizes[replacement] = sizes[node]
            roots[region] = replacement
            return
        }
        let index = self.index
        guard let parent = index.parents[node], case let .branch(axis, children) = nodes[parent] else {
            preconditionFailure("Cannot detach a node outside its tree.")
        }
        let siblings = children.filter { $0 != node }
        guard siblings.count == 1, let survivor = siblings.first else {
            nodes[parent] = .branch(axis, siblings)
            return
        }
        if let grandparent = index.parents[parent], case let .branch(direction, others) = nodes[grandparent] {
            nodes[grandparent] = .branch(direction, others.map { $0 == parent ? survivor : $0 })
        } else {
            roots[region] = survivor
        }
        sizes[survivor] = sizes.removeValue(forKey: parent)
        nodes.removeValue(forKey: parent)
    }

    mutating func remove(_ source: SplitSource) throws -> Bool {
        let open = Set(items.keys)
        defer { retireKeys(of: open.subtracting(items.keys)) }
        let index = self.index
        if case .tab(let tab) = source, index.groups[tab] == nil {
            // An opening the tree shown leaves out still closes, in both arrangements.
            guard items.removeValue(forKey: tab) != nil else { throw SplitEditError.missingSource }
            tabOrder.removeAll { $0 == tab }
            removeAssignmentsAside([tab])
            return true
        }
        let node: SplitNodeID
        switch source {
        case .tab(let tab):
            guard let group = index.groups[tab] else { throw SplitEditError.missingSource }
            node = group
        case .node(let id): node = id
        }
        guard let region = index.regions[node], let domain = regionDomains[region] else { throw SplitEditError.missingSource }
        let oldOrder = groups(in: region)
        let oldActive = activeGroups[domain]
        switch source {
        case .tab(let tab):
            removeTab(tab, from: node)
            items.removeValue(forKey: tab)
            tabOrder.removeAll { $0 == tab }
            pruneEmptyGroup(node, in: region)
            removeAssignmentsAside([tab])
        case .node:
            if roots[region] == node, case let .group(tabs, _) = nodes[node], tabs.isEmpty { return false }
            let removed = nodeIDs(under: node)
            detachNode(node, from: region)
            var closed: [SplitTabID] = []
            for id in removed {
                if case let .group(tabs, _) = nodes.removeValue(forKey: id) {
                    for tab in tabs { items.removeValue(forKey: tab) }
                    closed += tabs
                }
                sizes.removeValue(forKey: id)
            }
            tabOrder.removeAll { items[$0] == nil }
            removeAssignmentsAside(closed)
        }
        repairActiveGroup(in: region, previousOrder: oldOrder, previousActive: oldActive)
        return true
    }

    mutating func setActiveGroup(_ group: SplitNodeID, in region: SplitRegionID) {
        guard let domain = regionDomains[region] else { preconditionFailure("Workspace group has no region.") }
        active = group
        activeGroups[domain] = group
    }

    mutating func repairActiveGroup(in region: SplitRegionID, previousOrder: [SplitNodeID], previousActive: SplitNodeID?) {
        guard let domain = regionDomains[region], let previousActive, nodes[previousActive] == nil else { return }
        let position = previousOrder.firstIndex(of: previousActive) ?? 0
        let neighbors = previousOrder.enumerated().filter { nodes[$0.element] != nil }
        // If both neighbors are equally close, the successor takes the focus.
        let nearest = neighbors.min { (abs($0.offset - position), -$0.offset) < (abs($1.offset - position), -$1.offset) }
        guard let replacement = nearest?.element ?? groups(in: region).first else { return }
        activeGroups[domain] = replacement
        if active == previousActive { active = replacement }
    }
}

extension SplitLayout {
    /// Keeps the declared keys of `closed` openings among the keys a newer declaration does not open again.
    mutating func retireKeys(of closed: Set<SplitTabID>) {
        for tab in closed {
            if let key = seeds.removeValue(forKey: tab) { closedKeys.insert(key) }
        }
    }
}
