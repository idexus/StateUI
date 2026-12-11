// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    /// Every group, region by region in declaration order, each region's in tree order.
    var allGroups: [SplitNodeID] { regions.flatMap { groups(in: $0) } }

    /// The region of every group and branch, read from one index.
    var groupRegions: [SplitNodeID: SplitRegionID] { index.regions }

    /// A group's tabs in order, without a context for each.
    func tabIDs(in group: SplitNodeID) -> [SplitTabID] {
        guard case let .group(tabs, _) = nodes[group] else { return [] }
        return tabs
    }

    /// Each branch's dividers: the branch, the child before the divider and the divider's own direction.
    var boundaries: [(SplitNodeID, SplitNodeID, Orientation)] {
        var result: [(SplitNodeID, SplitNodeID, Orientation)] = []
        func add(_ branch: SplitNodeID, _ axis: Orientation, _ children: [SplitNodeID]) {
            for child in children.dropLast() { result.append((branch, child, axis == .horizontal ? .vertical : .horizontal)) }
        }
        for (id, node) in skeleton { if case let .branch(axis, children) = node { add(id, axis, children) } }
        for (id, node) in nodes { if case let .branch(axis, children) = node { add(id, axis, children) } }
        return result
    }

    /// The maximizations a host lays the tree out by, each scope one the tree shows: a sole region's slot, which the
    /// tree leaves out, stands for the region's own tree.
    var workspaceMaximized: [SplitWorkspaceMaximized] {
        maximized.compactMap { entry in
            node(of: entry.target).map { target in
                var scope = entry.scope
                if let id = scope, id == skeletonRoot, case .region(let region)? = skeleton[id] { scope = roots[region] }
                return SplitWorkspaceMaximized(scope: scope, target: target)
            }
        }
    }

    /// The tree a workspace element lays out, naming each place by the element `place` finds for it. A preview's tree
    /// may hold groups with no places yet.
    func workspaceTree(_ place: (SplitPlace) -> ElementID?, previewing: Bool = false) -> SplitWorkspaceNode {
        workspaceNode(skeletonRoot, place, previewing)
    }

    private func workspaceNode(_ id: SplitNodeID, _ place: (SplitPlace) -> ElementID?, _ previewing: Bool) -> SplitWorkspaceNode {
        if let part = skeleton[id] {
            switch part {
            case .region(let region):
                guard let root = roots[region] else { preconditionFailure("Workspace region has no root.") }
                return workspaceNode(root, place, previewing)
            case let .branch(axis, children):
                return workspaceBranch(id, axis, children, place, previewing)
            }
        }
        switch nodes[id] {
        case let .group(tabs, selected):
            let frame = place(.frame(id)), header = place(.header(id)), tools = place(.tools(id)), menu = place(.menu(id))
            precondition(previewing || (frame != nil && header != nil && tools != nil && menu != nil),
                         "Workspace group has no place on its element.")
            let placed = tabs.compactMap { tab in place(.tab(tab)).map { (tab, $0) } }
            let content = selected.flatMap { tab in items[tab].flatMap { place(.content(tab, item: AnyHashable($0))) } }
                ?? (tabs.isEmpty ? place(.empty(id)) : nil)
            return .group(SplitWorkspaceGroup(node: id, frame: frame, header: header, tools: tools, menu: menu,
                                              tabIDs: placed.map(\.0), tabs: placed.map(\.1),
                                              selected: selected.flatMap { chosen in placed.firstIndex { $0.0 == chosen } },
                                              content: content, tabPicker: place(.tabPicker(id)),
                                              menuWithTabs: place(.menuWithTabs(id)), ground: place(.headerGround(id)),
                                              edge: place(.headerEdge(id))))
        case let .branch(axis, children):
            return workspaceBranch(id, axis, children, place, previewing)
        case nil:
            preconditionFailure("Workspace tree refers to an unknown node.")
        }
    }

    private func workspaceBranch(_ id: SplitNodeID, _ axis: Orientation, _ children: [SplitNodeID],
                                 _ place: (SplitPlace) -> ElementID?, _ previewing: Bool) -> SplitWorkspaceNode {
        let shown = children.map { child in
            let size = sizes[child] ?? SplitLayoutSize()
            return SplitWorkspaceChild(node: child, length: size.length, minimum: size.minimum, maximum: size.maximum,
                                    adjusted: size.adjusted, content: workspaceNode(child, place, previewing))
        }
        let dividers = children.dropLast().map { child -> ElementID? in
            guard let divider = place(.divider(id, after: child)) else {
                precondition(previewing, "Workspace divider has no place.")
                return nil
            }
            return divider
        }
        return .branch(SplitWorkspaceBranch(node: id, orientation: axis, children: shown, dividers: dividers,
                                            slackWeight: slack[id] ?? 0, isBetweenRegions: skeleton[id] != nil))
    }
}
