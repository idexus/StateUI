// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension SplitLayout where Item: Codable {
    /// The layout as it can come back: its openings, the keys of declared openings since closed, and every
    /// arrangement's groups, selections and sizes. No maximization and no arrangement shown go into it.
    /// Design: docs/design/core/workspace.md#an-archive
    public func archive() -> SplitLayoutArchive<Item> {
        var aside = self
        aside.swapVariant()
        let shown = archived(self), kept = other == nil ? [] : [archived(aside)]
        return SplitLayoutArchive(
            version: 1,
            openings: tabOrder.compactMap { tab in items[tab].map { .init(id: tab, item: $0, key: seeds[tab]) } },
            closedKeys: closedKeys.sorted(),
            arrangements: ([shown] + kept).sorted { $0.variant < $1.variant },
            lastNode: lastNode, lastTab: lastTab)
    }

    /// Takes back what `archive` kept, onto this layout's declaration: each region the archive names gets its groups,
    /// a region it does not name keeps the declared one with the openings it still holds by their keys, and an
    /// opening declared under a key the archive closed stays closed. An archive that does not fit throws
    /// `SplitEditError.invalidArchive` and changes nothing; a restored layout never gives a number it gave before.
    /// Design: docs/design/core/workspace.md#an-archive
    public mutating func restore(from archive: SplitLayoutArchive<Item>) throws {
        var draft = self
        try draft.install(archive)
        draft.revision = revision + 1
        draft.instance = SplitLayoutInstance()
        self = draft
    }

    private func archived(_ layout: SplitLayout) -> SplitLayoutArchive<Item>.Arrangement {
        let keys = Dictionary(layout.regionNames.map { ($0.value, $0.key) }, uniquingKeysWith: { first, _ in first })
        let regions = layout.regions.compactMap { region in
            layout.roots[region].map { SplitLayoutArchive<Item>.Region(key: keys[region], root: $0) }
        }
        let nodes = layout.nodes.keys.sorted { $0.rawValue < $1.rawValue }.compactMap { id -> SplitLayoutArchive<Item>.Node? in
            let size = layout.sizes[id].map(Self.length)
            let slack = layout.slack[id], scope: Bool? = layout.scopes.contains(id) ? true : nil
            switch layout.nodes[id] {
            case let .group(tabs, selected)?:
                return .init(id: id, tabs: tabs, selected: selected, axis: nil, children: nil, size: size, slack: nil,
                             maximizationScope: scope)
            case let .branch(axis, children)?:
                return .init(id: id, tabs: nil, selected: nil, axis: axis.archived, children: children, size: size,
                             slack: slack, maximizationScope: scope)
            case nil:
                return nil
            }
        }
        var slots: [SplitLayoutArchive<Item>.RegionSlot] = []
        func walk(_ id: SplitNodeID, _ path: [Int]) {
            if let size = layout.sizes[id], size.adjusted != nil { slots.append(.init(path: path, length: Self.length(size))) }
            if case let .branch(_, children)? = layout.skeleton[id] {
                for (index, child) in children.enumerated() { walk(child, path + [index]) }
            }
        }
        walk(layout.skeletonRoot, [])
        return .init(variant: layout.variant == .landscape ? "landscape" : "portrait", regions: regions, nodes: nodes,
                     active: layout.active, regionSlots: slots)
    }

    private static func length(_ size: SplitLayoutSize) -> SplitLayoutArchive<Item>.Length {
        let declared = size.length.archived
        return .init(kind: declared.kind, value: declared.value, minimum: size.minimum, maximum: size.maximum,
                     adjusted: size.adjusted.map { .init(kind: $0.archived.kind, value: $0.archived.value) })
    }
}

extension SplitLayout where Item: Codable {
    /// Installs `archive` onto this layout's declaration, or throws having changed nothing a caller keeps.
    private mutating func install(_ archive: SplitLayoutArchive<Item>) throws {
        guard archive.version == 1 else { throw SplitEditError.invalidArchive }
        var pool: [SplitTabID: SplitLayoutArchive<Item>.Opening] = [:]
        var keyed: [String: SplitTabID] = [:]
        for opening in archive.openings {
            guard pool.updateValue(opening, forKey: opening.id) == nil else { throw SplitEditError.invalidArchive }
            if let key = opening.key {
                guard keyed.updateValue(opening.id, forKey: key) == nil, !archive.closedKeys.contains(key) else {
                    throw SplitEditError.invalidArchive
                }
            }
        }
        let variants = archive.arrangements.map(\.variant)
        guard Set(variants).count == variants.count, variants.allSatisfy({ ["landscape", "portrait"].contains($0) }),
              other != nil || variants.allSatisfy({ $0 == "landscape" }) else { throw SplitEditError.invalidArchive }

        // A declared opening of this layout stands for the archived one under its key; one the archive does not
        // hold is no opening here.
        let declared = seeds.compactMapValues { keyed[$0] }
        let showsLandscape = variant == .landscape
        let shown = archive.arrangements.first { ($0.variant == "landscape") == showsLandscape }
        let aside = archive.arrangements.first { ($0.variant == "landscape") != showsLandscape }
        // Every number a tree keeps - its region arrangement, the declared groups of the regions the archive does
        // not name - is taken before an archived group is given one.
        var used = Set<UInt64>()
        for (tree, arrangement) in [(self, shown), (asideTree(), aside)] {
            guard let tree else { continue }
            used.formUnion(tree.skeleton.keys.map(\.rawValue))
            let named = Set((arrangement?.regions ?? []).compactMap { regionID(for: $0.key) })
            for region in tree.regions where !named.contains(region) {
                if let root = tree.roots[region] { used.formUnion(tree.nodeIDs(under: root).map(\.rawValue)) }
            }
        }
        var next = max(lastNode, archive.lastNode, archive.arrangements.flatMap(\.nodes).map(\.id.rawValue).max() ?? 0)
        try installTree(shown, pool: pool, declared: declared, used: &used, next: &next)
        if other != nil {
            swapVariant()
            do {
                try installTree(aside, pool: pool, declared: declared, used: &used, next: &next)
            } catch {
                swapVariant()
                throw error
            }
            swapVariant()
        }
        items = pool.mapValues(\.item)
        tabOrder = archive.openings.map(\.id)
        seeds = Dictionary(uniqueKeysWithValues: archive.openings.compactMap { opening in opening.key.map { (opening.id, $0) } })
        closedKeys = Set(archive.closedKeys)
        lastTab = max(lastTab, archive.lastTab, archive.openings.map(\.id.rawValue).max() ?? 0)
        lastNode = next
    }

    /// The region an archive names by `key`; nil names the one region of a single-domain layout.
    private func regionID(for key: String?) -> SplitRegionID? {
        if let key { return regionNames[key] }
        let keys = Set(regionNames.values)
        return regions.count == 1 && !keys.contains(regions[0]) ? regions[0] : nil
    }

    private func asideTree() -> SplitLayout? {
        guard other != nil else { return nil }
        var aside = self
        aside.swapVariant()
        return aside
    }

    /// Installs one arrangement into the tree shown: the archived groups of each region it names, the declared groups
    /// of each it does not, every number fresh where another tree holds it already.
    private mutating func installTree(
        _ arrangement: SplitLayoutArchive<Item>.Arrangement?, pool: [SplitTabID: SplitLayoutArchive<Item>.Opening],
        declared: [SplitTabID: SplitTabID], used: inout Set<UInt64>, next: inout UInt64
    ) throws {
        maximized = []
        var archived: [SplitRegionID: SplitNodeID] = [:]
        let byID = Dictionary((arrangement?.nodes ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard byID.count == arrangement?.nodes.count ?? 0 else { throw SplitEditError.invalidArchive }
        for region in arrangement?.regions ?? [] {
            guard let id = regionID(for: region.key), regions.contains(id), archived.updateValue(region.root, forKey: id) == nil else {
                throw SplitEditError.invalidArchive
            }
        }
        var placed = Set<SplitTabID>(), reached = Set<SplitNodeID>()
        var newNodes: [SplitNodeID: SplitLayoutNode] = [:], newSizes: [SplitNodeID: SplitLayoutSize] = [:]
        var newSlack: [SplitNodeID: Double] = [:], newScopes = Set<SplitNodeID>()
        var renamed: [SplitNodeID: SplitNodeID] = [:]
        func fresh(_ id: SplitNodeID) -> SplitNodeID {
            if let known = renamed[id] { return known }
            var chosen = id
            if used.contains(id.rawValue) {
                next += 1
                chosen = SplitNodeID(rawValue: next)
            }
            used.insert(chosen.rawValue)
            renamed[id] = chosen
            return chosen
        }
        func take(_ id: SplitNodeID, domain: Item.Domain, depth: Int) throws -> SplitNodeID {
            guard depth < 64, let node = byID[id], reached.insert(id).inserted else { throw SplitEditError.invalidArchive }
            let mine = fresh(id)
            if let size = node.size { newSizes[mine] = try Self.size(size) }
            if let share = node.slack {
                guard share.isFinite, share >= 0, node.axis != nil else { throw SplitEditError.invalidArchive }
                newSlack[mine] = share
            }
            if node.maximizationScope == true { newScopes.insert(mine) }
            if let tabs = node.tabs, node.axis == nil, node.children == nil {
                for tab in tabs {
                    guard let opening = pool[tab], opening.item.splitDomain == domain, placed.insert(tab).inserted else {
                        throw SplitEditError.invalidArchive
                    }
                }
                guard node.selected.map(tabs.contains) ?? tabs.isEmpty else { throw SplitEditError.invalidArchive }
                newNodes[mine] = .group(tabs, selected: node.selected)
            } else if let axis = node.axis.flatMap(Orientation.init(archived:)), let children = node.children,
                      node.tabs == nil, node.selected == nil, children.count >= 2 {
                newNodes[mine] = .branch(axis, try children.map { try take($0, domain: domain, depth: depth + 1) })
            } else {
                throw SplitEditError.invalidArchive
            }
            return mine
        }
        // The archived regions place their openings first; a declared region takes what is left by key.
        for region in regions {
            guard let domain = regionDomains[region], let root = archived[region] else { continue }
            if let declaredRoot = roots[region] {
                for id in nodeIDs(under: declaredRoot) {
                    nodes.removeValue(forKey: id)
                    sizes.removeValue(forKey: id)
                    slack.removeValue(forKey: id)
                    scopes.remove(id)
                }
            }
            roots[region] = try take(root, domain: domain, depth: 0)
        }
        for region in regions where archived[region] == nil {
            if let root = roots[region] {
                // A region the archive does not name: its declared groups, holding the openings it still has.
                for id in nodeIDs(under: root) {
                    if case let .group(tabs, selected) = nodes[id] {
                        let kept = tabs.compactMap { declared[$0] }.filter { placed.insert($0).inserted }
                        let shown = selected.flatMap { declared[$0] }.flatMap { kept.contains($0) ? $0 : nil } ?? kept.first
                        nodes[id] = .group(kept, selected: shown)
                    }
                }
            }
        }
        guard reached.count == byID.count else { throw SplitEditError.invalidArchive }
        nodes.merge(newNodes) { _, archived in archived }
        sizes.merge(newSizes) { _, archived in archived }
        slack.merge(newSlack) { _, archived in archived }
        scopes.formUnion(newScopes)
        for slot in arrangement?.regionSlots ?? [] {
            var id = skeletonRoot
            for index in slot.path {
                guard case let .branch(_, children)? = skeleton[id], children.indices.contains(index) else { id = SplitNodeID(rawValue: 0); break }
                id = children[index]
            }
            guard sizes[id] != nil else { continue }
            sizes[id]?.adjusted = try Self.size(slot.length).adjusted
        }
        let groups = allGroups
        active = arrangement?.active.flatMap { renamed[$0] }.flatMap { groups.contains($0) ? $0 : nil } ?? groups.first
        activeGroups = [:]
        for region in regions {
            guard let domain = regionDomains[region], let first = self.groups(in: region).first else { continue }
            if activeGroups[domain] == nil { activeGroups[domain] = first }
        }
        if let active, let region = index.regions[active], let domain = regionDomains[region] { activeGroups[domain] = active }
    }

    private static func size(_ length: SplitLayoutArchive<Item>.Length) throws -> SplitLayoutSize {
        guard let declared = GridLength(archived: length.kind, length.value), length.minimum.isFinite, length.minimum >= 0,
              length.maximum.map({ $0.isFinite && $0 >= length.minimum }) ?? true else { throw SplitEditError.invalidArchive }
        var size = SplitLayoutSize(length: declared, minimum: length.minimum, maximum: length.maximum)
        if let adjusted = length.adjusted {
            guard let value = GridLength(archived: adjusted.kind, adjusted.value) else { throw SplitEditError.invalidArchive }
            size.adjusted = value
        }
        return size
    }
}

private extension GridLength {
    var archived: (kind: String, value: Double) {
        switch self {
        case .automatic: ("automatic", 0)
        case .proportional(let share): ("proportional", share)
        case .fixed(let points): ("fixed", points)
        }
    }

    init?(archived kind: String, _ value: Double) {
        guard value.isFinite, value >= 0 else { return nil }
        switch kind {
        case "automatic": self = .automatic
        case "proportional" where value > 0: self = .proportional(value)
        case "fixed": self = .fixed(value)
        default: return nil
        }
    }
}

private extension Orientation {
    var archived: String { self == .horizontal ? "horizontal" : "vertical" }

    init?(archived: String) {
        switch archived {
        case "horizontal": self = .horizontal
        case "vertical": self = .vertical
        default: return nil
        }
    }
}
