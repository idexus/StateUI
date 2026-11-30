// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What part an element plays in what a host shows, the same on every host.
/// Design: docs/design/host/tree.md#the-native-half
@_spi(Host) extension NodeType {
    /// The arrangements of pages a window shows: a page, a stack of them, tabs, a sidebar view.
    public static let pageTypes: Set<NodeType> = [.page, .navigationStack, .tabView, .sidebarView]

    /// The views that take the room they are given rather than asking one: a list, a motion layout, a map, a web
    /// view - a sheet holding one stands at its platform's standard size (`SheetSizeArithmetic`).
    public static let roomTakingTypes: Set<NodeType> = [.itemsView, .motionLayout, .map, .webView]

    /// What runs an engine of its own - a web view's, a map's - which would run on for as long as its view is
    /// drawn: a leaving subtree holding one is not kept.
    public static let engineTypes: Set<NodeType> = [.map, .webView]

    /// The entries that have no view of their own: structure, and the parts of another's view.
    public static let viewlessTypes: Set<NodeType> = [
        .application, .scene, .window, .anchor, .sheet, .titleView, .bottomView, .toolbarGroup, .toolbarButton,
        .toolbarToggle, .toolbarLabel, .menuBar, .contextMenu, .menu, .menuItem, .menuToggle, .menuSeparator, .buttonMenu, .textSpans,
        .textSpan,
    ]

    /// What stands on a bar among its groups: an action, a setting, words.
    public static let toolbarItemTypes: Set<NodeType> = [.toolbarButton, .toolbarToggle, .toolbarLabel]

    /// The entries a menu draws itself.
    public static let menuTypes: Set<NodeType> = [
        .menuBar, .contextMenu, .buttonMenu, .menu, .menuItem, .menuToggle, .menuSeparator,
    ]

    /// What is declared on an element to furnish the chrome or the window rather than stand in its room.
    public static let slotTypes: Set<NodeType> = [
        .toolbarGroup, .titleView, .bottomView, .menuBar, .contextMenu, .buttonMenu, .overlay, .popover, .sheet,
    ]

    /// The elements that lay words out in their room, and how - a label's bare, a button's in its box: one whose place
    /// travels stands no narrower than its words need where it is bound (`LayoutValues.words`).
    /// Design: docs/design/host/motion.md#words-on-the-way
    public static let laidOutWords: [NodeType: LaidOutWords] = [.text: .bare, .button: .boxed]

    /// Where an element that says no horizontal alignment stands across its slot (`LayoutValues.horizontal`): a link
    /// at its words' size at the start - read and clicked on its words, as every platform's link is - any other
    /// filling it.
    /// Design: docs/design/host/layout.md#the-layout-arithmetic
    public static let unsaidHorizontal: [NodeType: Int32] = [.link: 0]
}

@_spi(Host) extension MountedElement {
    /// Whether this element has no view of its own (`NodeType.viewlessTypes`).
    public var isViewless: Bool {
        NodeType.viewlessTypes.contains(type)
    }
}
