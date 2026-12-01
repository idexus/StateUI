// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    /// Fills a group's or branch's nearest maximization scope with it - the closest marked region or branch above
    /// it, or the whole workspace - leaving everything outside that scope as it stands.
    /// Design: docs/design/core/workspace.md#maximizing
    public mutating func maximize(_ node: SplitNodeID) throws {
        try apply(revealing: false) { draft in
            guard draft.nodes[node] != nil, draft.region(of: node) != nil else { throw SplitEditError.missingSource }
            return draft.maximize(SplitMaximization(target: .node(node), scope: draft.scope(of: node)))
        }
    }

    /// Selects a tab and maximizes its group with its tabs and tools, in one edit.
    public mutating func maximize(_ tab: SplitTabID) throws {
        try apply(revealing: false) { draft in
            guard let group = draft.group(of: tab), let region = draft.region(of: group),
                  case let .group(tabs, selected) = draft.nodes[group] else { throw SplitEditError.missingSource }
            var changed = false
            if selected != tab || draft.active != group {
                draft.nodes[group] = .group(tabs, selected: tab)
                draft.setActiveGroup(group, in: region)
                changed = true
            }
            return draft.maximize(SplitMaximization(target: .tab(tab), scope: draft.scope(of: group))) || changed
        }
    }

    /// Returns a maximized group or branch to its place in the tree; one not maximized stays as it is.
    public mutating func restore(_ node: SplitNodeID) throws {
        try apply(revealing: false) { draft in
            guard draft.nodes[node] != nil else { throw SplitEditError.missingSource }
            let kept = draft.maximized.filter { draft.node(of: $0.target) != node }
            guard kept.count != draft.maximized.count else { return false }
            draft.maximized = kept
            return true
        }
    }

    /// Returns a selected tab's maximized group to its place; a tab its group does not show restores nothing.
    public mutating func restore(_ tab: SplitTabID) throws {
        guard items[tab] != nil else { throw SplitEditError.missingSource }
        guard isMaximized(tab), let group = group(of: tab) else { return }
        try restore(group)
    }

    /// Whether this group or branch fills its scope, asked for itself or by its selected tab.
    public func isMaximized(_ node: SplitNodeID) -> Bool {
        maximized.contains { self.node(of: $0.target) == node }
    }

    /// Whether this tab is its group's selected tab and the group fills its scope.
    public func isMaximized(_ tab: SplitTabID) -> Bool {
        guard let group = group(of: tab), selected(in: group) == tab else { return false }
        return isMaximized(group)
    }

    /// The group or branch Escape returns: the maximization holding the active group, else the last asked for.
    func maximizationToRestore() -> SplitNodeID? {
        let targets = maximized.compactMap { node(of: $0.target) }
        guard let active else { return targets.last }
        return targets.last { $0 == active || ancestors(of: active).contains($0) } ?? targets.last
    }

    /// The group or branch a maximization fills its scope with.
    func node(of target: SplitMaximization.Target) -> SplitNodeID? {
        switch target {
        case .node(let id): nodes[id] != nil ? id : nil
        case .tab(let tab): group(of: tab)
        }
    }

    /// Every node above `node` in the tree shown: its branches, its region's slot and the region arrangement's
    /// branches, nearest first.
    func ancestors(of node: SplitNodeID) -> [SplitNodeID] {
        let locations = index
        var chain: [SplitNodeID] = []
        var current = locations.parents[node]
        while let id = current {
            chain.append(id)
            current = locations.parents[id]
        }
        var parents: [SplitNodeID: SplitNodeID] = [:]
        for (id, part) in skeleton { if case let .branch(_, children) = part { for child in children { parents[child] = id } } }
        var slot: SplitNodeID?
        if let region = locations.regions[node] {
            slot = skeleton.first { $0.value == .region(region) }?.key
        } else if skeleton[node] != nil {
            slot = parents[node]
        }
        while let id = slot {
            chain.append(id)
            slot = parents[id]
        }
        return chain
    }

    /// The nearest marked ancestor of a node, or nil for the whole workspace.
    func scope(of node: SplitNodeID) -> SplitNodeID? {
        ancestors(of: node).first { scopes.contains($0) }
    }

    private func overlaps(_ first: SplitNodeID?, _ second: SplitNodeID?) -> Bool {
        guard let first, let second else { return true }
        return first == second || ancestors(of: second).contains(first) || ancestors(of: first).contains(second)
    }

    private mutating func maximize(_ entry: SplitMaximization) -> Bool {
        guard !maximized.contains(entry) else { return false }
        maximized = maximized.filter { !overlaps($0.scope, entry.scope) } + [entry]
        return true
    }

    /// Keeps the maximizations an edit left valid: each target still standing under the same nearest scope, a later
    /// one where two scopes came to overlap, and none covering the group an edit activated.
    mutating func normalizeMaximized(revealing group: SplitNodeID?) {
        var kept: [SplitMaximization] = []
        for entry in maximized {
            guard let target = node(of: entry.target), scope(of: target) == entry.scope else { continue }
            if let group, group != target, !ancestors(of: group).contains(target),
               entry.scope == nil || ancestors(of: group).contains(entry.scope!) { continue }
            kept.removeAll { overlaps($0.scope, entry.scope) }
            kept.append(entry)
        }
        maximized = kept
    }
}
