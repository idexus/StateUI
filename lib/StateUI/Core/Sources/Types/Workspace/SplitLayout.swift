// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The editable value of a workspace. Each region retains its identity and accepts one domain of items.
/// Copy a layout to try an edit independently. A successful edit changes its revision once.
///
///     enum Document: String, SplitItem { case readme, notes }
///     let layout = SplitLayout<Document>(.columns(.group([.readme]), .group([.notes])))
public struct SplitLayout<Item: SplitItem>: Equatable {
    /// The version of the layout, initially zero. An edit that leaves the layout unchanged preserves this value.
    public internal(set) var revision: UInt64 = 0

    /// The regions of the tree shown, in the order they were declared, including the implicit region of a
    /// single-domain layout.
    public internal(set) var regions: [SplitRegionID] = []

    /// The arrangement shown. A layout made with one arrangement always shows `.landscape`.
    public internal(set) var variant = SplitVariant.landscape

    var skeletonRoot = SplitNodeID(rawValue: 0)
    var skeleton: [SplitNodeID: SplitSkeletonNode] = [:]
    var regionNames: [String: SplitRegionID] = [:]
    var regionTitles: [SplitRegionID: String] = [:]
    var regionDomains: [SplitRegionID: Item.Domain] = [:]
    var roots: [SplitRegionID: SplitNodeID] = [:]
    var nodes: [SplitNodeID: SplitLayoutNode] = [:]
    var sizes: [SplitNodeID: SplitLayoutSize] = [:]
    var slack: [SplitNodeID: Double] = [:]
    var active: SplitNodeID?
    var activeGroups: [Item.Domain: SplitNodeID] = [:]
    var scopes: Set<SplitNodeID> = []
    var maximized: [SplitMaximization] = []
    var other: SplitVariantTree<Item.Domain>?
    var tabOrder: [SplitTabID] = []
    var items: [SplitTabID: Item] = [:]
    /// The key each declared opening was declared under, and the keys of declared openings since closed.
    var seeds: [SplitTabID: String] = [:]
    var closedKeys: Set<String> = []
    var lastNode: UInt64 = 0
    var lastTab: UInt64 = 0
    var instance = SplitLayoutInstance()
    var lastRegion: UInt64 = 0
    /// A layout decoded from its coded form: what it installs over the declaration it lands on; nil for any other.
    var awaiting: SplitAwaitingDeclaration<Item>?

    /// A layout of nothing - its tree a branch of no regions - which only a decoded one stands as until it lands
    /// over a declaration.
    init() {
        skeleton[skeletonRoot] = .branch(.horizontal, [])
    }

    /// Opens the given groups in one region accepting the default domain.
    public init(_ groups: SplitGroups<Item>) where Item.Domain == SplitDefaultDomain {
        self.init(SplitPreset(content: .leaf(SplitRegionPreset(key: nil, title: "", domain: .content, groups: groups.preset))))
    }

    /// Creates a layout from named regions. Each initial item must belong to its region's declared domain.
    public init(regions: SplitRegions<Item>) {
        self.init(regions.preset)
    }

    private init(_ preset: SplitPreset<SplitRegionPreset<Item>>) {
        var seeds: [(id: SplitRegionID, region: SplitRegionPreset<Item>, path: String)] = []
        let arrangement = preset.mapLeaves(at: "regions") { region, path in
            let id = SplitRegionID(rawValue: UInt64(seeds.count) + 1)
            seeds.append((id, region, path))
            return id
        }
        regions = seeds.map(\.id)
        lastRegion = UInt64(seeds.count)
        for (id, region, path) in seeds {
            if let key = region.key {
                precondition(regionNames[key] == nil, "\(path): duplicate region key '\(key)'.")
                regionNames[key] = id
            }
            regionTitles[id] = region.title
            regionDomains[id] = region.domain
            roots[id] = materialize(region.groups, accepting: region.domain, at: region.key.map { "\(path).\($0)" } ?? path)
        }
        skeletonRoot = materialize(arrangement)
    }

    /// The region declared with this key, if the tree shown holds it.
    public func region(named key: String) -> SplitRegionID? { regionNames[key].flatMap { roots[$0] != nil ? $0 : nil } }

    mutating func allocateTab() -> SplitTabID {
        lastTab += 1
        return SplitTabID(rawValue: lastTab)
    }

    mutating func allocateNode() -> SplitNodeID {
        lastNode += 1
        return SplitNodeID(rawValue: lastNode)
    }

    // The skeleton's IDs follow the groups', so a group's ID does not depend on how the regions are arranged.
    private mutating func materialize(_ preset: SplitPreset<SplitRegionID>) -> SplitNodeID {
        let id = allocateNode()
        sizes[id] = preset.size
        if preset.scope { scopes.insert(id) }
        switch preset.content {
        case .leaf(let region): skeleton[id] = .region(region)
        case let .branch(axis, children):
            var ids: [SplitNodeID] = []
            for child in children { ids.append(materialize(child)) }
            skeleton[id] = .branch(axis, ids)
        }
        return id
    }

    private mutating func materialize(_ preset: SplitPreset<[Item]>, accepting domain: Item.Domain, at path: String) -> SplitNodeID {
        let id = allocateNode()
        sizes[id] = preset.size
        if preset.scope { scopes.insert(id) }
        preset.size.validate(at: path)
        switch preset.content {
        case .leaf(let values):
            var tabs: [SplitTabID] = []
            for (position, value) in values.enumerated() {
                precondition(value.splitDomain == domain, "\(path).tabs[\(position)]: item belongs to a different domain.")
                let tab = allocateTab()
                items[tab] = value
                tabOrder.append(tab)
                tabs.append(tab)
            }
            nodes[id] = .group(tabs, selected: tabs.first)
            if active == nil { active = id }
            if activeGroups[domain] == nil { activeGroups[domain] = id }
        case let .branch(axis, children):
            let ids = children.enumerated().map { index, child in
                materialize(child, accepting: domain, at: "\(path)[\(index)]")
            }
            nodes[id] = .branch(axis, ids)
        }
        return id
    }
}
