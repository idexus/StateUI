// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Places a workspace surface's children by its logical tree: each branch divides its rectangle with the same
/// sizing as a split view, and each group stands its header over its content inside its panel.
/// Design: docs/design/host/workspace.md#one-element-many-places
@_spi(Host) public enum SplitWorkspaceArithmetic {
    /// The size of a place's element offered a width and a height, either unbounded.
    public typealias Measure = (ElementID, Double?, Double?) -> Size

    /// The least room the whole arrangement needs, and its natural size where an axis is unbounded; each divider
    /// takes `dividerThickness`, and `headerSpacing` stands between each panel's header and its content.
    @MainActor
    public static func size(of arrangement: SplitWorkspaceArrangement, padding: Insets, width: Double?, height: Double?,
                            dividerThickness: Double, headerSpacing: Double = 0, measure: @escaping Measure) -> Size {
        let tree = Tree(arrangement: arrangement, dividerThickness: dividerThickness, headerSpacing: headerSpacing,
                        measure: measure)
        let horizontal = padding.start + padding.end, vertical = padding.top + padding.bottom
        func axis(_ offered: Double?, _ orientation: Orientation, _ edges: Double) -> Double {
            let least = tree.minimum(arrangement.root, orientation) + edges
            guard let offered, offered.isFinite else { return max(least, tree.ideal(arrangement.root, orientation) + edges) }
            return max(least, offered)
        }
        return Size(width: axis(width, .horizontal, horizontal), height: axis(height, .vertical, vertical))
    }

    /// Every place's frame and every divider's slot in physical coordinates, the arrangement filling `bounds`.
    /// `sizings` holds each branch's adjustments; `preview` stands in for one branch while its divider moves; each
    /// divider takes `dividerThickness`, and `headerSpacing` stands between each panel's header and its content. A
    /// content in `underHeader` - one ignoring the top of its safe area - reaches under its header and keeps it clear;
    /// one in `edged` too, whose rows pass under the header, stands a line at the foot of the header's ground.
    /// Design: docs/design/host/workspace.md#content-under-a-header
    @MainActor
    public static func places(of arrangement: SplitWorkspaceArrangement, in bounds: Rect, padding: Insets,
                              direction: LayoutDirection, sizings: inout [SplitNodeID: SplitSizing],
                              preview: (branch: SplitNodeID, sizing: SplitSizing)? = nil, dividerThickness: Double,
                              headerSpacing: Double = 0, underHeader: Set<ElementID> = [], edged: Set<ElementID> = [],
                              measure: @escaping Measure) -> SplitWorkspacePlacement {
        var tree = Tree(arrangement: arrangement, dividerThickness: dividerThickness, headerSpacing: headerSpacing,
                        measure: measure)
        tree.underHeader = underHeader
        tree.edged = edged
        var result = SplitWorkspacePlacement()
        let room = bounds.inset(padding)
        let least = Size(width: tree.minimum(arrangement.root, .horizontal), height: tree.minimum(arrangement.root, .vertical))
        // A room short of the panels' minimums shows the active group alone, its picker before its tabs; a room not
        // measured yet is none. Design: docs/design/host/workspace.md#a-narrow-room
        if room.width > 0, room.height > 0, least.width > room.width + 0.5 || least.height > room.height + 0.5,
           let group = tree.shownAlone() {
            tree.picker = arrangement.picker
            tree.place(group, in: room, direction: direction, sizings: &sizings, preview: preview, into: &result)
            result.extent = Size(width: bounds.width, height: bounds.height)
            result.isNarrow = true
            return result
        }
        let canvas = Rect(x: room.x, y: room.y, width: max(room.width, least.width), height: max(room.height, least.height))
        // A maximization of the whole workspace lays its target out in the whole room; the rest stand nowhere.
        let root = tree.targets[nil].flatMap { Tree.find($0, in: arrangement.root) } ?? tree.filled(arrangement.root)
        tree.place(root, in: canvas, direction: direction, sizings: &sizings, preview: preview, into: &result)
        result.extent = Size(width: max(bounds.width, canvas.width + padding.start + padding.end),
                             height: max(bounds.height, canvas.height + padding.top + padding.bottom))
        return result
    }

    /// The sizing key of a child: its node's whole number, which a platform's `Int` may be too narrow to hold, never a
    /// renderer identity.
    static func key(_ node: SplitNodeID) -> ElementID { .named(String(node.rawValue)) }

    /// Gives each branch's sizing the adjustments its arrangement committed, forgetting branches that left. Returns
    /// the branches present.
    @discardableResult
    public static func commit(_ arrangement: SplitWorkspaceArrangement, into sizings: inout [SplitNodeID: SplitSizing]) -> Set<SplitNodeID> {
        var branches: [SplitNodeID: SplitWorkspaceBranch] = [:]
        func collect(_ node: SplitWorkspaceNode) {
            guard case .branch(let branch) = node else { return }
            branches[branch.node] = branch
            for child in branch.children { collect(child.content) }
        }
        collect(arrangement.root)
        sizings = sizings.filter { branches[$0.key] != nil }
        for (id, branch) in branches {
            let committed = SplitAdjustment(orientation: branch.orientation, sizes: branch.children.compactMap { child in
                child.adjusted.map { SplitElementAdjustment(element: key(child.node), declared: child.length, value: $0) }
            }, slackWeight: branch.slackWeight)
            sizings[id, default: SplitSizing()].apply([committed])
        }
        return Set(branches.keys)
    }

    @MainActor
    private struct Tree {
        let arrangement: SplitWorkspaceArrangement
        let measure: Measure
        /// The room each divider takes between neighboring panels.
        let dividerThickness: Double
        /// The room between each panel's header and its content.
        let headerSpacing: Double
        /// The picker standing before a header's tabs, in a room that shows one group alone.
        var picker: ElementID?
        /// The contents reaching under their panel's header.
        var underHeader: Set<ElementID> = []
        /// Of them, those whose rows pass under it.
        var edged: Set<ElementID> = []

        init(arrangement: SplitWorkspaceArrangement, dividerThickness: Double, headerSpacing: Double,
             measure: @escaping Measure) {
            self.arrangement = arrangement
            self.dividerThickness = dividerThickness
            self.headerSpacing = max(0, headerSpacing)
            self.measure = measure
        }

        /// The group a narrow room shows: the active one, else the first; nil for a tree of one group, which has
        /// nothing to choose between.
        func shownAlone() -> SplitWorkspaceNode? {
            func groups(_ node: SplitWorkspaceNode) -> [SplitWorkspaceNode] {
                switch node {
                case .group: return [node]
                case .branch(let branch): return branch.children.flatMap { groups($0.content) }
                }
            }
            let all = groups(arrangement.root)
            guard all.count > 1 else { return nil }
            return arrangement.active.flatMap { Self.find($0, in: arrangement.root) } ?? all.first
        }
        var targets: [SplitNodeID?: SplitNodeID] {
            Dictionary(arrangement.maximized.map { ($0.scope, $0.target) }, uniquingKeysWith: { _, last in last })
        }

        static func find(_ id: SplitNodeID, in node: SplitWorkspaceNode) -> SplitWorkspaceNode? {
            switch node {
            case .group(let group): return group.node == id ? node : nil
            case .branch(let branch):
                if branch.node == id { return node }
                return branch.children.lazy.compactMap { find(id, in: $0.content) }.first
            }
        }
        var inset: Double { arrangement.inset }
        var gap: Double { max(0, GeometryArithmetic.distance(dividerThickness)) }

        static let spacing = 4.0

        func natural(_ id: ElementID?) -> Size { id.map { measure($0, nil, nil) } ?? .zero }

        /// The height of a group's header strip: its tallest tab, tool row or menu, or its own words measured at the
        /// strip's width.
        func strip(_ group: SplitWorkspaceGroup, width: Double? = nil) -> Double {
            max(group.header.map { measure($0, width, nil).height } ?? 0,
                ([group.tools, group.menu, group.menuWithTabs, group.tabPicker, picker] + group.tabs.map { $0 })
                    .map { natural($0).height }.max() ?? 0)
        }

        /// What a node stands as: the target a maximization of its own scope fills it with, else itself.
        func filled(_ node: SplitWorkspaceNode, slot: SplitNodeID? = nil) -> SplitWorkspaceNode {
            let own: SplitNodeID
            switch node {
            case .group(let group): own = group.node
            case .branch(let branch): own = branch.node
            }
            return (slot.flatMap { targets[$0] } ?? targets[own]).flatMap { Tree.find($0, in: node) } ?? node
        }

        /// A child's slot along its branch, read by the rule its branch's sizing reads it; `ideal` its content's.
        func slot(_ child: SplitWorkspaceChild, _ axis: Orientation, ideal: Double = 0) -> SplitSlot {
            SplitSlot(id: SplitWorkspaceArithmetic.key(child.node), length: child.length,
                      minimum: max(child.minimum, minimum(child.content, axis)), maximum: child.maximum, ideal: ideal)
        }

        func minimum(_ node: SplitWorkspaceNode, _ axis: Orientation) -> Double {
            switch node {
            case .group(let group):
                return axis == .horizontal ? 2 * inset + natural(group.menu).width : 2 * inset + strip(group) + headerSpacing
            case .branch(let branch):
                // A child's bounds are lengths along its branch; across it, only the content's minimum counts.
                guard axis == branch.orientation else { return branch.children.map { minimum($0.content, axis) }.max() ?? 0 }
                let sizes = branch.children.map { slot($0, axis).lower }
                return sizes.reduce(0, +) + Double(max(0, sizes.count - 1)) * gap
            }
        }

        func ideal(_ node: SplitWorkspaceNode, _ axis: Orientation) -> Double {
            switch node {
            case .group(let group):
                let content = group.content.map { measure($0, nil, nil) } ?? .zero
                // The tools yield first and the menu names them, so they ask no room of the panel.
                let parts = (group.tabs.map { $0 } + [group.menu]).map { natural($0).width }.filter { $0 > 0 }
                let across = max(natural(group.header).width, parts.reduce(0, +) + Self.spacing * Double(max(0, parts.count - 1)))
                return axis == .horizontal ? max(across, content.width) + 2 * inset
                    : strip(group) + headerSpacing + content.height + 2 * inset
            case .branch(let branch):
                guard axis == branch.orientation else {
                    return branch.children.map { max(minimum($0.content, axis), ideal($0.content, axis)) }.max() ?? 0
                }
                let sizes = branch.children.map { slot($0, axis, ideal: ideal($0.content, axis)).preferred }
                return sizes.reduce(0, +) + Double(max(0, sizes.count - 1)) * gap
            }
        }

        /// The tabs from the strip's start, the tools and the menu at its end. The menu always stands; every tab
        /// stands where all fit, else their button, else none and the menu stands as its twin listing them. The tools
        /// stand only beside every tab, where they fit too: the menu names them.
        /// Design: docs/design/host/workspace.md#a-headers-tabs
        func placeHeader(_ group: SplitWorkspaceGroup, in strip: Rect, direction: LayoutDirection,
                         into result: inout SplitWorkspacePlacement) {
            func at(_ x: Double, _ width: Double) -> Rect {
                direction.places(Rect(x: strip.x + x, y: strip.y, width: width, height: strip.height), in: strip)
            }
            let menu = natural(group.menu).width, tools = natural(group.tools).width
            let room = max(0, strip.width - menu - Self.spacing)
            var start = 0.0
            if let picker {
                let width = min(natural(picker).width, room)
                result.places[picker] = at(0, width)
                start = min(room, width + Self.spacing)
            }
            let widths = group.tabs.map { natural($0).width }
            let button = natural(group.tabPicker).width
            let form = SplitTabStrip.form(widths, button: button, room: room - start, spacing: Self.spacing)
            let shownMenu = form == .menu ? group.menuWithTabs ?? group.menu : group.menu
            if let place = shownMenu { result.places[place] = at(max(0, strip.width - menu), min(menu, strip.width)) }
            var x = start
            switch form {
            case .tabs:
                for (index, tab) in group.tabs.enumerated() {
                    result.places[tab] = at(x, widths[index])
                    x += widths[index] + Self.spacing
                }
            case .button:
                if let place = group.tabPicker { result.places[place] = at(start, button) }
            case .menu:
                break
            }
            var words = room
            if form == .tabs, let place = group.tools, tools > 0, x + tools <= room {
                result.places[place] = at(room - tools, tools)
                words = room - tools - Self.spacing
            }
            // The strip's own place is where its tabs or their button stand, under them; the tools and the menu stand
            // beside it.
            if let header = group.header { result.places[header] = at(start, max(0, words - start)) }
        }

        func place(_ node: SplitWorkspaceNode, in rect: Rect, direction: LayoutDirection,
                   sizings: inout [SplitNodeID: SplitSizing], preview: (branch: SplitNodeID, sizing: SplitSizing)?,
                   into result: inout SplitWorkspacePlacement) {
            switch node {
            case .group(let group):
                if let frame = group.frame { result.places[frame] = rect }
                let width = max(0, rect.width - 2 * inset)
                let top = min(max(0, rect.height - 2 * inset), strip(group, width: width))
                let strip = Rect(x: rect.x + inset, y: rect.y + inset, width: width, height: top)
                placeHeader(group, in: strip, direction: direction, into: &result)
                if let content = group.content {
                    let gap = min(headerSpacing, max(0, rect.height - 2 * inset - top))
                    if underHeader.contains(content) {
                        result.places[content] = Rect(x: rect.x + inset, y: rect.y + inset, width: width,
                                                      height: max(0, rect.height - 2 * inset))
                        result.clearances[content] = Clearance(top: top + gap, left: 0, bottom: 0, right: 0)
                        // The header's ground, as deep as what the content keeps clear, over the content's rows.
                        if let ground = group.ground {
                            result.places[ground] = Rect(x: strip.x, y: strip.y, width: width, height: top + gap)
                        }
                        if let edge = group.edge, edged.contains(content) {
                            result.places[edge] = Rect(x: strip.x, y: strip.y + top + gap - 1, width: width, height: 1)
                        }
                    } else {
                        result.places[content] = Rect(x: rect.x + inset, y: rect.y + inset + top + gap, width: width,
                                                      height: max(0, rect.height - 2 * inset - top - gap))
                    }
                }
                result.groups[group.node] = rect
            case .branch(let branch):
                let axis = branch.orientation, horizontal = axis == .horizontal
                let slots = branch.children.map { child in
                    slot(child, axis, ideal: child.length == .automatic ? ideal(child.content, axis) : 0)
                }
                var sizing = sizings[branch.node] ?? SplitSizing()
                let available = horizontal ? rect.width : rect.height
                var allocation = sizing.allocation(slots, orientation: axis, available: available, divider: gap)
                sizings[branch.node] = sizing
                result.allocations[branch.node] = allocation
                result.children[branch.node] = branch.children.map(\.node)
                if let preview, preview.branch == branch.node {
                    var moving = preview.sizing
                    allocation = moving.allocation(slots, orientation: axis, available: available, divider: gap)
                }
                func frame(_ offset: Double, _ length: Double) -> Rect {
                    let local = horizontal ? Rect(x: rect.x + offset, y: rect.y, width: length, height: rect.height)
                        : Rect(x: rect.x, y: rect.y + offset, width: rect.width, height: length)
                    return direction.places(local, in: rect)
                }
                for (index, child) in branch.children.enumerated() where allocation.lengths.indices.contains(index) {
                    // A scope a maximization fills - the slot or the tree standing in it - holds its target alone.
                    place(filled(child.content, slot: child.node), in: frame(allocation.origins[index], allocation.lengths[index]),
                          direction: direction, sizings: &sizings, preview: preview, into: &result)
                }
                for (index, divider) in branch.dividers.enumerated() where allocation.dividerOrigins.indices.contains(index) {
                    guard let divider else { continue }
                    result.dividers[divider] = SplitWorkspaceDivider(
                        branch: branch.node, index: index, slot: frame(allocation.dividerOrigins[index], gap),
                        allocation: allocation)
                }
            }
        }
    }
}
