// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    func destinationRegion(for target: SplitTarget) throws -> SplitRegionID {
        switch target {
        case .regionEdge(let region, _):
            guard roots[region] != nil else { throw SplitEditError.missingTarget }
            return region
        case .edge(let node, _):
            guard let region = region(of: node) else { throw SplitEditError.missingTarget }
            return region
        case .group(let group, let before):
            guard let region = region(of: group) else { throw SplitEditError.missingTarget }
            guard case let .group(tabs, _)? = nodes[group] else { throw SplitEditError.unsupportedTarget }
            if let before, !tabs.contains(before) { throw SplitEditError.staleTarget }
            return region
        case let .between(split, first, second):
            guard let region = region(of: split) else { throw SplitEditError.missingTarget }
            guard case let .branch(_, children)? = nodes[split] else { throw SplitEditError.unsupportedTarget }
            guard let slot = children.firstIndex(of: first), children.dropFirst(slot + 1).first == second
            else { throw SplitEditError.staleTarget }
            return region
        }
    }

    mutating func insertTabs(_ tabs: [SplitTabID], selected: SplitTabID?, in group: SplitNodeID, before: SplitTabID?) throws {
        guard case var .group(order, selection)? = nodes[group] else { throw SplitEditError.unsupportedTarget }
        if let before {
            guard let slot = order.firstIndex(of: before) else { throw SplitEditError.staleTarget }
            order.insert(contentsOf: tabs, at: slot)
        } else {
            order.append(contentsOf: tabs)
        }
        if let selected { selection = selected }
        nodes[group] = .group(order, selected: selection)
    }

    /// The levels a region's tree of groups holds at most, so an archive keeps every tree an edit makes.
    static var deepest: Int { 64 }

    mutating func insertNode(_ node: SplitNodeID, at target: SplitTarget) throws {
        let region = try destinationRegion(for: target)
        try place(node, at: target, in: region)
        guard let root = roots[region], levels(under: root) <= Self.deepest else { throw SplitEditError.tooDeep }
    }

    private func levels(under node: SplitNodeID) -> Int {
        guard case let .branch(_, children)? = nodes[node] else { return 1 }
        return 1 + (children.map(levels(under:)).max() ?? 0)
    }

    private mutating func place(_ node: SplitNodeID, at target: SplitTarget, in region: SplitRegionID) throws {
        switch target {
        case .group:
            throw SplitEditError.unsupportedTarget
        case let .between(parent, first, second):
            guard case let .branch(axis, children)? = nodes[parent], let slot = children.firstIndex(of: second)
            else { throw SplitEditError.staleTarget }
            sizes[node] = dividedShare(from: [first, second], fraction: 0.25)
            var order = children
            order.insert(node, at: slot)
            nodes[parent] = .branch(axis, order)
        case let .edge(anchor, edge):
            if let parent = self.parent(of: anchor), case let .branch(axis, children)? = nodes[parent],
               axis == edge.axis, let slot = children.firstIndex(of: anchor) {
                sizes[node] = dividedShare(from: [anchor], fraction: 0.5)
                var order = children
                order.insert(node, at: edge.precedes ? slot : slot + 1)
                nodes[parent] = .branch(axis, order)
            } else {
                wrap(anchor, with: node, toward: edge, in: region)
            }
        case let .regionEdge(_, edge):
            guard let root = roots[region] else { throw SplitEditError.missingTarget }
            if case let .group(tabs, _)? = nodes[root], tabs.isEmpty {
                sizes[node] = sizes.removeValue(forKey: root)
                nodes.removeValue(forKey: root)
                roots[region] = node
            } else {
                wrap(root, with: node, toward: edge, in: region)
            }
        }
    }

    private mutating func wrap(_ anchor: SplitNodeID, with node: SplitNodeID, toward edge: SplitEdge, in region: SplitRegionID) {
        let branch = allocateNode()
        if let parent = parent(of: anchor), case let .branch(axis, children)? = nodes[parent] {
            nodes[parent] = .branch(axis, children.map { $0 == anchor ? branch : $0 })
        } else {
            roots[region] = branch
        }
        sizes[branch] = sizes[anchor]
        sizes[anchor] = SplitLayoutSize()
        sizes[node] = SplitLayoutSize()
        nodes[branch] = .branch(edge.axis, edge.precedes ? [node, anchor] : [anchor, node])
    }

    private mutating func dividedShare(from neighbors: [SplitNodeID], fraction: Double) -> SplitLayoutSize {
        var declared: [Double] = [], effective: [Double] = []
        for neighbor in neighbors {
            var size = sizes[neighbor] ?? SplitLayoutSize()
            if case .proportional(let weight) = size.adjusted ?? size.length { effective.append(weight) }
            if case .proportional(let weight) = size.length {
                declared.append(weight)
                size.length = .proportional(max(Double.leastNonzeroMagnitude, weight * (1 - fraction)))
            }
            if case .proportional(let weight)? = size.adjusted, weight > 0 {
                size.adjusted = .proportional(max(Double.leastNonzeroMagnitude, weight * (1 - fraction)))
            }
            sizes[neighbor] = size
        }
        func share(of weights: [Double]) -> GridLength {
            guard let peak = weights.max() else { return .fill }
            guard peak > 0 else { return .proportional(0) }
            let scaled = weights.reduce(0) { $0 + $1 / peak }
            return .proportional(max(Double.leastNonzeroMagnitude, scaled * fraction * peak))
        }
        let length = share(of: declared), working = share(of: effective)
        return SplitLayoutSize(length: length, adjusted: length == working ? nil : working)
    }
}

extension SplitEdge {
    var axis: Orientation {
        switch self {
        case .start, .end: .horizontal
        case .top, .bottom: .vertical
        }
    }

    var precedes: Bool { self == .start || self == .top }
}
