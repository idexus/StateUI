// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    /// The highest tab or group number a layout gives, the highest an archive keeps.
    static var lastNumber: UInt64 { UInt64(Int64.max) }

    // The allocator, selection and topology commit together. Design: docs/design/core/workspace.md#an-atomic-edit
    mutating func apply<Result>(revealing: Bool = true, _ edit: (inout Self) throws -> (Result, Bool)) throws -> Result {
        var next = self
        let (result, changed) = try edit(&next)
        if changed {
            guard next.lastTab <= Self.lastNumber, next.lastNode <= Self.lastNumber else { throw SplitEditError.exhausted }
            next.normalizeMaximized(revealing: revealing && next.active != active ? next.active : nil)
            next.revision += 1
            self = next
        }
        return result
    }

    mutating func apply(revealing: Bool = true, _ edit: (inout Self) throws -> Bool) throws {
        try apply(revealing: revealing) { draft in ((), try edit(&draft)) }
    }

    /// Opens a new tab at the destination and activates its group. Equal items can have independent openings.
    @discardableResult
    public mutating func open(_ item: Item, at target: SplitTarget) throws -> SplitTabID {
        try apply { draft in
            let region = try draft.destinationRegion(for: target)
            guard draft.regionDomains[region] == item.splitDomain else { throw SplitEditError.incompatibleDomain }
            let tab = draft.allocateTab()
            let group: SplitNodeID
            if case let .group(destination, before) = target {
                try draft.insertTabs([tab], selected: tab, in: destination, before: before)
                group = destination
            } else {
                group = draft.makeGroup(tabs: [tab])
                try draft.insertNode(group, at: target)
            }
            draft.items[tab] = item
            draft.tabOrder.append(tab)
            draft.setActiveGroup(group, in: region)
            draft.placeAside([tab], selected: tab, in: region)
            return (tab, true)
        }
    }

    /// Creates an empty group beside the given group. Its region determines which items it can accept.
    @discardableResult
    public mutating func split(_ group: SplitNodeID, toward edge: SplitEdge) throws -> SplitNodeID {
        try apply { draft in
            guard let region = draft.region(of: group) else { throw SplitEditError.missingSource }
            guard case .group = draft.nodes[group] else { throw SplitEditError.unsupportedTarget }
            let newGroup = draft.makeGroup(tabs: [])
            try draft.insertNode(newGroup, at: .edge(of: group, edge))
            draft.setActiveGroup(newGroup, in: region)
            return (newGroup, true)
        }
    }

    /// Moves an existing tab, group or branch. Rejection or an unchanged position preserves the entire layout.
    public mutating func move(_ source: SplitSource, to target: SplitTarget) throws {
        try apply { try $0.moveSource(source, to: target) }
    }

    /// Selects an open tab and activates the group containing it.
    public mutating func select(_ tab: SplitTabID) throws {
        try apply { draft in
            let index = draft.index
            guard let group = index.groups[tab], let region = index.regions[group],
                  case let .group(tabs, selected) = draft.nodes[group] else { throw SplitEditError.missingSource }
            guard selected != tab || draft.active != group else { return false }
            draft.nodes[group] = .group(tabs, selected: tab)
            draft.setActiveGroup(group, in: region)
            return true
        }
    }

    /// Activates a group, including an empty group, preserving the selected tabs in the other groups.
    public mutating func activate(_ group: SplitNodeID) throws {
        try apply { draft in
            guard let region = draft.region(of: group) else { throw SplitEditError.missingSource }
            guard case .group = draft.nodes[group] else { throw SplitEditError.unsupportedTarget }
            guard draft.active != group else { return false }
            draft.setActiveGroup(group, in: region)
            return true
        }
    }

    /// Closes an opening or a subtree and all its openings. Each region retains a group that accepts new tabs.
    public mutating func close(_ source: SplitSource) throws {
        try apply { try $0.remove(source) }
    }

    /// Gives the adjustable children of a branch equal shares, preserving their limits and any fixed slots. The
    /// branch is a region's own, from `tree(in:)`, or one between regions, from `regionTree`.
    public mutating func equalize(_ split: SplitNodeID) throws {
        try apply { try $0.adjustChildren(of: split, equalizing: true) }
    }

    /// Restores the child slots of a branch to their declared lengths. The branch is a region's own, from
    /// `tree(in:)`, or one between regions, from `regionTree`.
    public mutating func resetSize(_ split: SplitNodeID) throws {
        try apply { try $0.adjustChildren(of: split, equalizing: false) }
    }

    /// Records the sizing a user committed by moving a divider of one branch of the region or group tree.
    mutating func adjust(_ change: SplitBranchAdjustment) throws {
        try apply { draft in
            guard let (_, children) = draft.branch(change.branch) else { throw SplitEditError.missingSource }
            guard children == change.children else { throw SplitEditError.staleTarget }
            guard change.slackWeight.isFinite && change.slackWeight >= 0 else { throw SplitEditError.unsupportedTarget }
            let values = Dictionary(uniqueKeysWithValues: change.sizes.map { ($0.node, $0) })
            for adjusted in change.sizes {
                guard let size = draft.sizes[adjusted.node], children.contains(adjusted.node), size.length == adjusted.declared
                else { throw SplitEditError.staleTarget }
                guard adjusted.value.adjusts(adjusted.declared) else { throw SplitEditError.unsupportedTarget }
            }
            var changed = false
            for child in children {
                guard var size = draft.sizes[child] else { preconditionFailure("Workspace child has no size.") }
                let value = values[child]?.value
                let adjustment = value == size.length ? nil : value
                if size.adjusted != adjustment {
                    size.adjusted = adjustment
                    draft.sizes[child] = size
                    changed = true
                }
            }
            let slack = change.slackWeight > 0 ? change.slackWeight : nil
            if draft.slack[change.branch] != slack {
                draft.slack[change.branch] = slack
                changed = true
            }
            return changed
        }
    }

    /// The axis and children of a branch in a region's tree or in the fixed region arrangement.
    func branch(_ id: SplitNodeID) -> (Orientation, [SplitNodeID])? {
        if case let .branch(axis, children)? = nodes[id] { return (axis, children) }
        if case let .branch(axis, children)? = skeleton[id] { return (axis, children) }
        return nil
    }

    private mutating func adjustChildren(of split: SplitNodeID, equalizing: Bool) throws -> Bool {
        guard nodes[split] != nil || skeleton[split] != nil else { throw SplitEditError.missingSource }
        guard let (_, children) = branch(split) else { throw SplitEditError.unsupportedTarget }
        var changed = slack.removeValue(forKey: split) != nil
        for child in children {
            guard var size = sizes[child] else { preconditionFailure("Workspace child has no size.") }
            if case .fixed = size.length { continue }
            let adjustment: GridLength? = equalizing && size.length != .fill ? .fill : nil
            if size.adjusted != adjustment {
                size.adjusted = adjustment
                sizes[child] = size
                changed = true
            }
        }
        return changed
    }
}
