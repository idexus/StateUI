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

    /// The page's search on the bar, apart from its actions (`ToolbarSearchField`): the first in reading order - the
    /// nearest declarer's - nil for none.
    public private(set) var search: MountedElement?

    /// What is said, once, of a search declared for a bar already holding one: it is left out.
    public static let secondSearchWords = "A page's bar holds one search: a second SearchField declared for it was left out"

    /// Whether the bar holds no action, on it or behind its overflow - its room alone holds none.
    public var isEmpty: Bool {
        BarPart.groups(of: start).isEmpty && BarPart.groups(of: end).isEmpty && overflowSections.isEmpty
    }

    /// The actions at the end in reading order, for a bar that draws no groups.
    public var primary: [MountedElement] { end.flatMap(\.items) }

    /// None.
    public init() {}

    /// The actions of `declared` standing in `pane` of a sidebar view's bar - all of them where it is nil, a page off
    /// any sidebar view - its sidebar shown on screen or not.
    init(_ declared: [Declared], pane: SidebarViewPane?, sidebarShown: Bool) {
        var placed: [(group: Declared, position: ToolbarPosition, index: Int)] = []
        for (index, group) in declared.enumerated() {
            guard var position = group.position else { continue }
            if let pane {
                var stands = group.pane
                // The sidebar's part not shown: its groups stand at the start of the detail's, or hide with it.
                if stands == .sidebar, !sidebarShown {
                    if group.hidesWithSidebar { continue }
                    (stands, position) = (.detail, position == .overflow ? .overflow : .start)
                }
                guard stands == pane else { continue }
            }
            placed.append((group, position, index))
        }

        for position in [ToolbarPosition.start, .end, .overflow] {
            let outerFirst = position != .end
            // By order, then the outer at the edge - first at the start, last at the end - then as declared.
            let key = { (each: (group: Declared, position: ToolbarPosition, index: Int)) in
                (each.group.order, outerFirst ? each.group.depth : -each.group.depth, each.index)
            }
            let standing = placed.filter { $0.position == position }.sorted { key($0) < key($1) }
            for each in standing {
                take(searchOf: each.group.element)
                guard let part = Self.part(of: each.group.element) else { continue }
                switch position {
                case .start: start.append(part)
                case .end: end.append(part)
                case .overflow: if case .group(let items) = part { overflowSections.append(items) }
                }
            }
        }
        // Room alone stands on no bar: with no action, neither does the room among them.
        if BarPart.groups(of: start + end).isEmpty { (start, end) = ([], []) }
    }

    /// Takes the search `group` holds as the bar's, where the bar holds none yet; a second is left out, said once.
    private mutating func take(searchOf group: MountedElement) {
        guard let found = group.children.first(where: { $0.type == .toolbarSearchField }) else { return }
        guard search == nil else { return Complaints.say(Self.secondSearchWords) }
        search = found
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
