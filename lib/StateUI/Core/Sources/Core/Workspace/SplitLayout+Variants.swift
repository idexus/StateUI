// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout {
    /// Makes each opening once and two arrangements of them: one for a workspace wider than tall, one for taller than
    /// wide. An arrangement can leave an opening out; it stays open and can be placed later with `move`.
    ///
    ///     enum Pane: Hashable { case document, tool }
    ///     enum Part: SplitItem {
    ///         case readme, files
    ///         var splitDomain: Pane { self == .readme ? .document : .tool }
    ///     }
    ///     let layout = SplitLayout<Part>(
    ///         openings: [.init("readme", .readme), .init("files", .files)],
    ///         landscape: .columns(.region("tools", title: "Tools", accepting: .tool,
    ///                                     content: .group("tools", tabs: ["files"])),
    ///                             .region("editors", title: "Editors", accepting: .document,
    ///                                     content: .group("documents", tabs: ["readme"]))),
    ///         portrait: .region("editors", title: "Editors", accepting: .document,
    ///                           content: .group("documents", tabs: ["readme"])))
    public init(openings: [SplitInitialTab<Item>], landscape: SplitArrangement<Item.Domain>,
                portrait: SplitArrangement<Item.Domain>) {
        var keys: [String: SplitTabID] = [:]
        for (index, opening) in openings.enumerated() {
            precondition(keys[opening.key] == nil, "openings[\(index)]: duplicate key '\(opening.key)'.")
            let tab = allocateTab()
            keys[opening.key] = tab
            items[tab] = opening.item
            seeds[tab] = opening.key
            tabOrder.append(tab)
        }
        build(portrait, keys: keys, at: "portrait")
        variant = .portrait
        other = SplitVariantTree()
        swapVariant()
        build(landscape, keys: keys, at: "landscape")
    }

    private mutating func build(_ arrangement: SplitArrangement<Item.Domain>, keys: [String: SplitTabID], at path: String) {
        var placed: Set<SplitTabID> = []
        func region(_ key: String, title: String, domain: Item.Domain, at path: String) -> SplitRegionID {
            if let known = regionNames[key] {
                precondition(regionDomains[known] == domain, "\(path): region '\(key)' accepts another domain elsewhere.")
                precondition(roots[known] == nil, "\(path): duplicate region key '\(key)'.")
                return known
            }
            lastRegion += 1
            let id = SplitRegionID(rawValue: lastRegion)
            regionNames[key] = id
            regionTitles[id] = title
            regionDomains[id] = domain
            return id
        }
        func groups(_ part: SplitArrangement<Item.Domain>, accepting domain: Item.Domain, at path: String) -> SplitNodeID {
            let id = allocateNode()
            part.size.validate(at: path)
            sizes[id] = part.size
            if part.scope { scopes.insert(id) }
            switch part.part {
            case let .group(_, names, selected):
                let tabs = names.enumerated().map { index, name -> SplitTabID in
                    guard let tab = keys[name] else { preconditionFailure("\(path).tabs[\(index)]: no opening named '\(name)'.") }
                    precondition(items[tab]?.splitDomain == domain, "\(path).tabs[\(index)]: '\(name)' belongs to a different domain.")
                    precondition(placed.insert(tab).inserted, "\(path).tabs[\(index)]: '\(name)' already stands in this arrangement.")
                    return tab
                }
                let chosen = selected.map { name -> SplitTabID in
                    guard let tab = keys[name], tabs.contains(tab) else { preconditionFailure("\(path): selects '\(name)', which it does not show.") }
                    return tab
                } ?? tabs.first
                nodes[id] = .group(tabs, selected: chosen)
                if active == nil { active = id }
                if activeGroups[domain] == nil { activeGroups[domain] = id }
            case let .branch(axis, children):
                var ids: [SplitNodeID] = []
                for (index, child) in children.enumerated() { ids.append(groups(child, accepting: domain, at: "\(path)[\(index)]")) }
                nodes[id] = .branch(axis, ids)
            case .region:
                preconditionFailure("\(path): a region stands inside another region.")
            }
            return id
        }
        func skeletonNode(_ part: SplitArrangement<Item.Domain>, at path: String) -> SplitNodeID {
            let id = allocateNode()
            part.size.validate(at: path)
            sizes[id] = part.size
            if part.scope { scopes.insert(id) }
            switch part.part {
            case let .region(key, title, domain, content):
                let named = region(key, title: title, domain: domain, at: "\(path).\(key)")
                regions.append(named)
                roots[named] = groups(content, accepting: domain, at: "\(path).\(key)")
                skeleton[id] = .region(named)
            case let .branch(axis, children):
                var ids: [SplitNodeID] = []
                for (index, child) in children.enumerated() { ids.append(skeletonNode(child, at: "\(path)[\(index)]")) }
                skeleton[id] = .branch(axis, ids)
            case .group:
                preconditionFailure("\(path): a group stands outside every region.")
            }
            return id
        }
        skeletonRoot = skeletonNode(arrangement, at: path)
    }

    /// Places `tabs`, opened in the tree shown, in the other tree too - in its same region's active group of their
    /// domain, or its first group, `selected` selected - so a turn of the device shows what was just opened. Where the
    /// other tree has no such region they stay aside there, as an opening it leaves out does.
    /// Design: docs/design/core/workspace.md#two-arrangements
    mutating func placeAside(_ tabs: [SplitTabID], selected: SplitTabID?, in region: SplitRegionID) {
        guard other != nil, !tabs.isEmpty else { return }
        swapVariant()
        defer { swapVariant() }
        guard roots[region] != nil, let domain = regionDomains[region] else { return }
        let active = activeGroups[domain].flatMap { self.region(of: $0) == region ? $0 : nil }
        guard let group = active ?? groups(in: region).first else { return }
        try? insertTabs(tabs, selected: selected, in: group, before: nil)
    }

    /// Exchanges the tree shown with the one kept aside.
    mutating func swapVariant() {
        guard var kept = other else { return }
        swap(&regions, &kept.regions)
        swap(&skeletonRoot, &kept.skeletonRoot)
        swap(&skeleton, &kept.skeleton)
        swap(&roots, &kept.roots)
        swap(&nodes, &kept.nodes)
        swap(&sizes, &kept.sizes)
        swap(&slack, &kept.slack)
        swap(&active, &kept.active)
        swap(&activeGroups, &kept.activeGroups)
        swap(&scopes, &kept.scopes)
        swap(&maximized, &kept.maximized)
        other = kept
        variant = variant == .landscape ? .portrait : .landscape
    }

    /// Shows the arrangement for `wanted`, keeping every opening, assignment and size of both. Returns whether the
    /// layout changed; showing another arrangement is no edit of either and leaves the revision as it was. A tab's
    /// maximization goes along where the tab stands selected under the same scope - the same region, or the whole
    /// workspace in both; every other maximization ends.
    /// Design: docs/design/core/workspace.md#two-arrangements
    @discardableResult
    mutating func show(_ wanted: SplitVariant) -> Bool {
        guard wanted != variant, other != nil else { return false }
        let carried = maximized.compactMap { entry -> (tab: SplitTabID, scope: SplitScopeCounterpart)? in
            guard case .tab(let tab) = entry.target, let scope = counterpart(of: entry.scope) else { return nil }
            return (tab, scope)
        }
        swapVariant()
        other?.maximized = []
        maximized = []
        for (tab, wanted) in carried {
            guard let group = group(of: tab), selected(in: group) == tab else { continue }
            let scope = scope(of: group)
            guard counterpart(of: scope) == wanted else { continue }
            maximized.append(SplitMaximization(target: .tab(tab), scope: scope))
        }
        return true
    }

    /// What a scope is in either arrangement: the whole workspace, or a region, which keeps its identity in both.
    private func counterpart(of scope: SplitNodeID?) -> SplitScopeCounterpart? {
        guard let scope else { return .workspace }
        guard case .region(let region)? = skeleton[scope] else { return nil }
        return .region(region)
    }

    /// Takes an opening out of the arrangement shown, keeping it open and placed wherever the other arrangement
    /// places it. `move` places it again.
    public mutating func unplace(_ tab: SplitTabID) throws {
        try apply { draft in
            guard draft.items[tab] != nil, draft.group(of: tab) != nil else { throw SplitEditError.missingSource }
            draft.removeAssignment(tab)
            return true
        }
    }

    /// Removes an opening's place in the tree shown: its group's successor takes the selection, an emptied group that
    /// is not its region's last leaves, and the region's active group moves on if it left.
    mutating func removeAssignment(_ tab: SplitTabID) {
        let locations = index
        guard let group = locations.groups[tab], let region = locations.regions[group], let domain = regionDomains[region] else { return }
        let order = groups(in: region), previous = activeGroups[domain]
        removeTab(tab, from: group)
        pruneEmptyGroup(group, in: region)
        repairActiveGroup(in: region, previousOrder: order, previousActive: previous)
    }

    /// Removes the openings' places from the arrangement kept aside.
    mutating func removeAssignmentsAside(_ tabs: [SplitTabID]) {
        guard other != nil, !tabs.isEmpty else { return }
        swapVariant()
        for tab in tabs { removeAssignment(tab) }
        swapVariant()
    }
}

/// A maximization scope as both arrangements know it.
private enum SplitScopeCounterpart: Equatable {
    case workspace
    case region(SplitRegionID)
}
