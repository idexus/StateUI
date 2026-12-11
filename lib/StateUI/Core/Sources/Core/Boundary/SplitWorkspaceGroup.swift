// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The children of a workspace element that present one group. In a preview, a group a drop would make has none.
@_spi(Host) public struct SplitWorkspaceGroup: Equatable, Sendable, HostRepresentable {
    /// The group's identity in its layout.
    public let node: SplitNodeID
    /// The panel drawn behind the header and content.
    public let frame: ElementID?
    /// The strip at the top of the panel, under the tabs.
    public let header: ElementID?
    /// The group's own controls, at the end of the strip.
    public let tools: ElementID?
    /// The `…` menu, after the tools: the tools that are buttons and the group's commands.
    public let menu: ElementID?
    /// The group's tabs, in order.
    public let tabIDs: [SplitTabID]
    /// The place of each of those tabs.
    public let tabs: [ElementID]
    /// The position of the selected tab, nil for an empty group.
    public let selected: Int?
    /// The selected tab's content, or what an empty group shows; nil when there is neither.
    public let content: ElementID?
    /// The button choosing the tab the group shows, which stands where its tabs do not fit; nil where none is.
    public let tabPicker: ElementID?
    /// The `…` menu listing the tabs too, which stands where neither they nor their button fit; nil where none is.
    public let menuWithTabs: ElementID?
    /// The header's ground, which stands under the header while the content reaches under it; nil where none is.
    public let ground: ElementID?
    /// The line at the ground's foot, which stands while the content's rows pass under the header; nil where none is.
    public let edge: ElementID?

    /// Names the places of one group; each tab has its place.
    public init(node: SplitNodeID, frame: ElementID?, header: ElementID?, tools: ElementID?, menu: ElementID?,
                tabIDs: [SplitTabID], tabs: [ElementID], selected: Int?, content: ElementID?,
                tabPicker: ElementID? = nil, menuWithTabs: ElementID? = nil, ground: ElementID? = nil,
                edge: ElementID? = nil) {
        precondition(tabIDs.count == tabs.count, "A workspace group names a place for each of its tabs.")
        self.node = node
        self.frame = frame
        self.header = header
        self.tools = tools
        self.menu = menu
        self.tabIDs = tabIDs
        self.tabs = tabs
        self.selected = selected
        self.content = content
        self.tabPicker = tabPicker
        self.menuWithTabs = menuWithTabs
        self.ground = ground
        self.edge = edge
    }

    /// The group and its places.
    public var memberValue: MemberValue {
        func place(_ id: ElementID?) -> MemberValue { id?.memberValue ?? .nothing }
        return .values([node.memberValue, place(frame), place(header), place(tools), place(menu),
                        .values(tabIDs.map(\.memberValue)), .values(tabs.map(\.memberValue)),
                        selected.map { .number(Double($0)) } ?? .nothing, place(content), place(tabPicker),
                        place(menuWithTabs), place(ground), place(edge)])
    }

    /// Reads a group's places; a selection must name one of its tabs.
    public init?(memberValue: MemberValue) {
        guard let parts = memberValue.values, parts.count == 13, let node = SplitNodeID(memberValue: parts[0]),
              let ids = parts[5].values, let words = parts[6].values, ids.count == words.count else { return nil }
        var places: [ElementID?] = []
        for index in [1, 2, 3, 4, 8, 9, 10, 11, 12] {
            if parts[index] == .nothing { places.append(nil); continue }
            guard let id = ElementID(memberValue: parts[index]) else { return nil }
            places.append(id)
        }
        let tabIDs = ids.compactMap(SplitTabID.init(memberValue:))
        let tabs = words.compactMap(ElementID.init(memberValue:))
        guard tabIDs.count == ids.count, tabs.count == words.count else { return nil }
        var selected: Int?
        if case .number(let position) = parts[7] {
            guard let index = Int(exactly: position), tabs.indices.contains(index) else { return nil }
            selected = index
        } else if parts[7] != .nothing { return nil }
        self.init(node: node, frame: places[0], header: places[1], tools: places[2], menu: places[3], tabIDs: tabIDs,
                  tabs: tabs, selected: selected, content: places[4], tabPicker: places[5], menuWithTabs: places[6],
                  ground: places[7], edge: places[8])
    }
}
