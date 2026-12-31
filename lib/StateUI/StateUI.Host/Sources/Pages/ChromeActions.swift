// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The actions a chrome shows, the same on every host: the groups standing on its page's bar - or on the part of its
/// sidebar view's one bar the page stands under - each at its position in reading order, one group one shared
/// background, and the overflow's sections.
/// Design: docs/design/host/pages.md#a-pages-actions
@_spi(Host) @MainActor public struct ChromeActions {
    /// The parts at the bar's start, in reading order: its groups, and the room among them.
    public private(set) var start: [BarPart] = []

    /// The parts at the bar's end, in reading order: its groups, and the room among them.
    public private(set) var end: [BarPart] = []

    /// The groups behind the overflow, each a section of it, in reading order.
    public private(set) var overflowSections: [[MountedElement]] = []

    /// The search on the bar (`ToolbarSearchField`): the nearest declarer's, a hidden sidebar's after every one of the
    /// detail's, one declarer's in reading order; nil for none. A page's top bar stands it apart from its actions, as its platform does; a bar at a page's foot and a
    /// toolbar standing in content hold it among their parts (`BarPart.search`).
    /// Design: docs/design/host/pages.md#a-bars-search
    public private(set) var search: MountedElement?

    /// What is said, once, of a search declared for a bar already holding one: it is left out.
    public static let secondSearchWords = "A bar holds one search: a second SearchField declared for it was left out"

    /// What is said, once, of a search at the foot of a page whose top bar holds one: it is left out.
    public static let bothBarsSearchWords = "A page holds one search on its bars: the SearchField in .toolbar(.bottom) was "
        + "left out beside the top bar's"

    /// What is said, once, of a sheet's page declaring items for a top bar no stack brings.
    /// Design: docs/design/host/pages.md#sheets
    public static let sheetWithNoBarWords = "A sheet has no bar of its own: the toolbar of a page in it stands nowhere until the "
        + "sheet holds a NavigationStack"

    /// The declared groups the bar takes, on it and behind its overflow.
    private(set) var groups: [MountedElement] = []

    /// Whether the bar holds no action, on it or behind its overflow - its room alone holds none.
    public var isEmpty: Bool {
        BarPart.groups(of: start).isEmpty && BarPart.groups(of: end).isEmpty && overflowSections.isEmpty
    }

    /// Whether the bar holds nothing to show: no action and no search.
    public var holdsNothing: Bool { isEmpty && search == nil }

    /// How many of the groups at the bar's end stand before the search held among them: those written before it there;
    /// none where it stands at the start, or the bar holds none.
    public var groupsBeforeSearch: Int {
        let place = end.firstIndex { if case .search = $0 { true } else { false } }
        return place.map { BarPart.groups(of: Array(end[..<$0])).count } ?? 0
    }

    /// The actions at the end in reading order, for a bar that draws no groups.
    public var primary: [MountedElement] { end.flatMap(\.items) }

    /// None.
    public init() {}

    /// The actions of `declared` standing in `pane` of a sidebar view's bar - all of them where it is nil, a page off
    /// any sidebar view - its sidebar shown on screen or not; its search among its parts where `holdsSearch` says.
    init(_ declared: [Declared], pane: SidebarViewPane?, sidebarShown: Bool, holdsSearch: Bool = false) {
        var placed: [Placed] = []
        for (index, group) in declared.enumerated() {
            guard let position = group.position else { continue }
            var each = Placed(group: group, position: position, index: index)
            if let pane {
                var stands = group.pane
                // The sidebar's part not shown: its groups stand at the start of the detail's, or hide with it.
                if stands == .sidebar, !sidebarShown {
                    if group.hidesWithSidebar { continue }
                    stands = .detail
                    (each.position, each.isMoved) = (position == .overflow ? .overflow : .start, true)
                }
                guard stands == pane else { continue }
            }
            placed.append(each)
        }
        groups = placed.map(\.group.element)
        let searches = placed.filter { Self.holdsSearch($0.group.element) }.sorted { $0.searchRank < $1.searchRank }
        search = searches.first?.group.element.children.first { $0.type == .toolbarSearchField }
        // A bar holds one: a second is left out, said once.
        if searches.count > 1 { Complaints.say(Self.secondSearchWords) }

        for position in Placed.reading {
            let outerFirst = position != .end
            // By order, then the outer at the edge - first at the start, last at the end - then as declared.
            let key = { (each: Placed) in
                (each.group.order, outerFirst ? each.group.depth : -each.group.depth, each.index)
            }
            let standing = placed.filter { $0.position == position }.sorted { key($0) < key($1) }
            for each in standing {
                let isSearch = holdsSearch && each.index == searches.first?.index
                guard let part = isSearch ? search.map(BarPart.search) : Self.part(of: each.group.element)
                else { continue }
                switch position {
                case .start: start.append(part)
                case .end: end.append(part)
                // No menu holds a field: a search placed behind the overflow stands at the bar's end.
                case .overflow:
                    switch part {
                    case .group(let items): overflowSections.append(items)
                    case .search: end.append(part)
                    case .space: break
                    }
                }
            }
        }
        // Room alone stands on no bar: with no action, neither does the room among them.
        if BarPart.groups(of: start + end).isEmpty, !holdsSearch || search == nil { (start, end) = ([], []) }
    }

    /// Whether `group` holds a search.
    static func holdsSearch(_ group: MountedElement) -> Bool {
        group.children.contains { $0.type == .toolbarSearchField }
    }

    /// A declared group where it stands on this bar.
    @MainActor private struct Placed {
        static let reading: [ToolbarPosition] = [.start, .end, .overflow]

        let group: Declared
        var position: ToolbarPosition
        let index: Int

        /// Whether it stands here in place of its sidebar's part, which is hidden.
        var isMoved = false

        /// How near its declarer stands for the bar's one search, the nearest lowest.
        var searchRank: (Int, Int, Int, Int, Int) {
            (isMoved ? 1 : 0, -group.depth, Self.reading.firstIndex(of: position) ?? 0, group.order, index)
        }
    }

    /// The same bar with no search on it.
    func withoutSearch() -> ChromeActions {
        var bar = self
        bar.search = nil
        let kept = { (parts: [BarPart]) in parts.filter { if case .search = $0 { false } else { true } } }
        (bar.start, bar.end) = (kept(start), kept(end))
        return bar
    }

    /// What a declared group stands as on its bar: its room where it holds one, else its items; nothing where it
    /// holds none.
    private static func part(of group: MountedElement) -> BarPart? {
        if let room = group.children.first(where: { $0.type == .toolbarSpacer }) { return .space(room) }
        let items = group.children.filter { NodeType.toolbarItemTypes.contains($0.type) }
        return items.isEmpty ? nil : .group(items)
    }

    /// A toolbar group as its declarer declares it.
    @MainActor struct Declared {
        let element: MountedElement

        /// How far out its declarer stands: below nought for an arrangement's own, the outermost lowest, else how deep
        /// in its page's tree it stands.
        let depth: Int

        /// The pane it stands in: its own, else its declarer's.
        let pane: SidebarViewPane

        let order: Int
        let hidesWithSidebar: Bool

        /// Where on the bar it stands; nil for a position no host knows.
        let position: ToolbarPosition?

        init(_ element: MountedElement, depth: Int, declarersPane: SidebarViewPane) {
            self.element = element
            self.depth = depth
            pane = element.value(.pane)?.enumeration.flatMap { SidebarViewPane(rawValue: Int32($0)) } ?? declarersPane
            order = element.whole(ToolbarGroupContract.order.token) ?? 0
            hidesWithSidebar = element.value(.hidesWithSidebar)?.bool ?? false
            position = element.value(.position)?.enumeration.map { ToolbarPosition(rawValue: Int32($0)) } ?? .end
        }
    }
}
