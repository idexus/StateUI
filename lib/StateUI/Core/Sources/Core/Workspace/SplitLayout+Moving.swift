// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    mutating func moveSource(_ source: SplitSource, to target: SplitTarget) throws -> Bool {
        switch source {
        case .tab(let tab):
            guard let item = items[tab] else { throw SplitEditError.missingSource }
            let destination = try destinationRegion(for: target)
            guard item.splitDomain == regionDomains[destination] else { throw SplitEditError.incompatibleDomain }
            return try moveTab(tab, to: target, in: destination)
        case .node(let node):
            guard let origin = region(of: node) else { throw SplitEditError.missingSource }
            let destination = try destinationRegion(for: target)
            guard let domain = regionDomains[destination], regionDomains[origin] == domain else { throw SplitEditError.incompatibleDomain }
            let subtree = nodeIDs(under: node)
            for id in subtree {
                if case let .group(tabs, _)? = nodes[id], !tabs.allSatisfy({ items[$0]?.splitDomain == domain }) {
                    throw SplitEditError.incompatibleDomain
                }
            }
            return try moveNode(node, subtree: subtree, from: origin, to: target, in: destination)
        }
    }

    private mutating func moveTab(_ tab: SplitTabID, to target: SplitTarget, in destination: SplitRegionID) throws -> Bool {
        let source = group(of: tab)
        let origin = source.flatMap { region(of: $0) }
        if case let .group(group, before) = target, group == source {
            guard case let .group(tabs, _)? = nodes[group], before != tab else { return false }
            var order = tabs.filter { $0 != tab }
            let index = before.flatMap { order.firstIndex(of: $0) } ?? order.endIndex
            order.insert(tab, at: index)
            guard order != tabs else { return false }
            nodes[group] = .group(order, selected: tab)
            setActiveGroup(group, in: destination)
            return true
        }
        let emptiesSource = source.map { nodes[$0] == .group([tab], selected: tab) } ?? false
        if case .regionEdge = target, emptiesSource, origin == destination,
           groups(in: destination).allSatisfy({ $0 == source || selected(in: $0) == nil }) { return false }
        if emptiesSource, let source, let reordered = reorderSibling(source, to: target, in: destination) {
            if reordered { setActiveGroup(source, in: destination) }
            return reordered
        }
        let insertion = emptiesSource ? targetAfterRemoving(source, for: target) : target
        if let source, let origin {
            let previous = groups(in: origin)
            let active = regionDomains[origin].flatMap { activeGroups[$0] }
            removeTab(tab, from: source)
            pruneEmptyGroup(source, in: origin)
            repairActiveGroup(in: origin, previousOrder: previous, previousActive: active)
        }
        let focus: SplitNodeID
        if case let .group(group, before) = insertion {
            try insertTabs([tab], selected: tab, in: group, before: before)
            focus = group
        } else {
            focus = makeGroup(tabs: [tab])
            try insertNode(focus, at: insertion)
        }
        setActiveGroup(focus, in: destination)
        return true
    }

    private mutating func moveNode(_ node: SplitNodeID, subtree: [SplitNodeID], from origin: SplitRegionID,
                                   to target: SplitTarget, in destination: SplitRegionID) throws -> Bool {
        let previous = groups(in: origin)
        let active = regionDomains[origin].flatMap { activeGroups[$0] }
        let first = subtree.first { if case .group? = nodes[$0] { true } else { false } }
        guard let focus = active.flatMap({ subtree.contains($0) ? $0 : nil }) ?? first else { throw SplitEditError.missingSource }
        if let anchor = target.anchor, anchor != node, subtree.contains(anchor) { throw SplitEditError.cycle }
        if case let .group(group, before) = target {
            guard case let .group(tabs, selected)? = nodes[node] else { throw SplitEditError.unsupportedTarget }
            guard group != node else { return false }
            detachNode(node, from: origin)
            nodes.removeValue(forKey: node)
            sizes.removeValue(forKey: node)
            try insertTabs(tabs, selected: selected, in: group, before: before)
            repairActiveGroup(in: origin, previousOrder: previous, previousActive: active)
            setActiveGroup(group, in: destination)
        } else {
            if case let .between(parent, _, _) = target, parent == node { throw SplitEditError.cycle }
            if let reordered = reorderSibling(node, to: target, in: destination) {
                if reordered { setActiveGroup(focus, in: destination) }
                return reordered
            }
            let insertion = targetAfterRemoving(node, for: target)
            detachNode(node, from: origin)
            try insertNode(node, at: insertion)
            repairActiveGroup(in: origin, previousOrder: previous, previousActive: active)
            setActiveGroup(focus, in: destination)
        }
        return true
    }

    // An edge or one end of a boundary can be the binary parent that collapses when its child leaves.
    private func targetAfterRemoving(_ node: SplitNodeID?, for target: SplitTarget) -> SplitTarget {
        guard let node, let parent = parent(of: node), case let .branch(_, children)? = nodes[parent], children.count == 2,
              let survivor = children.first(where: { $0 != node }) else { return target }
        switch target {
        case let .edge(anchor, edge) where anchor == parent: return .edge(of: survivor, edge)
        case let .between(split, first, second):
            return .between(split: split, first: first == parent ? survivor : first, second: second == parent ? survivor : second)
        default: return target
        }
    }

    // A reorder within the same branch keeps every slot, even in a two-child branch that would otherwise collapse.
    private mutating func reorderSibling(_ node: SplitNodeID, to target: SplitTarget, in region: SplitRegionID) -> Bool? {
        if case .edge(node, _) = target { return false }
        if case .regionEdge = target, roots[region] == node { return false }
        guard let parent = parent(of: node), case let .branch(axis, children)? = nodes[parent] else { return nil }
        var order = children.filter { $0 != node }
        let index: Int
        switch target {
        case let .edge(anchor, edge):
            guard edge.axis == axis, let slot = order.firstIndex(of: anchor) else { return nil }
            index = edge.precedes ? slot : slot + 1
        case let .between(split, first, second):
            guard split == parent else { return nil }
            if first == node || second == node { return false }
            guard let slot = order.firstIndex(of: second) else { return nil }
            index = slot
        case let .regionEdge(_, edge):
            guard roots[region] == parent && axis == edge.axis else { return nil }
            if (edge.precedes ? children.first : children.last) == node { return false }
            guard children.count == 2 else { return nil }
            index = edge.precedes ? 0 : order.endIndex
        case .group: return nil
        }
        order.insert(node, at: index)
        guard order != children else { return false }
        nodes[parent] = .branch(axis, order)
        return true
    }
}

private extension SplitTarget {
    var anchor: SplitNodeID? {
        switch self {
        case .group(let group, _), .edge(let group, _), .between(let group, _, _): group
        case .regionEdge: nil
        }
    }
}
