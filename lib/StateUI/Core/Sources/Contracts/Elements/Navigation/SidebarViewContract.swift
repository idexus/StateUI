// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A page holding two: a sidebar at the side and the page beside it.
public enum SidebarViewContract: ElementContract {
    /// The node type the contract declares.
    public static let nodeType: NodeType = "SidebarView"

    /// Every base host presents it by its platform's conventions, keeping
    /// StateUI's state contract.
    public static let layer: ElementLayer = .adaptive

    /// A sidebar view declares the bar over what it shows, the ground of its
    /// pages, the links its window is given and whether that window may
    /// close, and automation finds it by its name. It stands only at a window's or a sheet's root, where nothing
    /// presents it as an item, so it has no title or icon of its own: its
    /// pages have theirs.
    public static let tiers: [any Tier.Type] = [
        BarElementContract.self, BarScrollEdgeElementContract.self, BackgroundElementContract.self, OpenedLinkElementContract.self,
        WindowCloseElementContract.self, AutomationElementContract.self, KeyboardElementContract.self,
    ]

    /// Whether the sidebar is showing.
    public static let showsSidebar = ElementProperty<Self, Bool>("showsSidebar", layer: .native)

    /// Whether the sidebar view's bar offers the user its toggle, showing and hiding the sidebar; offered where
    /// unwritten.
    public static let showsSidebarToggle = ElementProperty<Self, Bool>("showsSidebarToggle", layer: .adaptive)

    /// The user showed or hid the sidebar, to the value it carries.
    public static let showsSidebarChanged = ElementEvent<Self, Bool>(
        "showsSidebarChanged", layer: .adaptive)

    /// What the sidebar stands on beside the detail; unwritten, the
    /// platform's own there.
    public static let sidebarBackground = ElementProperty<Self, Material>("sidebarBackground", layer: .adaptive)

    /// What the sidebar stands on while it slides over the detail; unwritten,
    /// the window's background laid over the platform's own surface there.
    public static let sidebarOverlayBackground = ElementProperty<Self, Material>("sidebarOverlayBackground", layer: .adaptive)

    /// Whether the sidebar lies over the detail rather than beside it, as the platform places it for the room: the
    /// host writes it.
    public static let sidebarOverlays = ElementProperty<Self, Bool>("sidebarOverlays", layer: .adaptive)

    /// The element's own members.
    public static let members: [any ContractMember] = [
        showsSidebar, showsSidebarToggle, showsSidebarChanged, sidebarBackground, sidebarOverlayBackground, sidebarOverlays,
    ]
}
