// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A setting on its page's bar, standing on or off - or, declared on a split
/// view, on the part of its bar it names: what a `Toggle` written on a bar is.
///
///     .toolbar {
///         Toggle(isOn: $showsInspector) { Label("Inspector", icon: "sidebar_filled.png") }
///             .offIcon("sidebar.png")
///     }
///
/// Choosing it turns its state over; the bar shows it on or off as the
/// platform shows a two-state button, and its `.offIcon` while it is off.
/// Its words are always its name - to assistive technology, in its tip and
/// in the overflow, where it stands checked or not. An item that acts is a
/// `Button` written there.
@_spi(Host) public struct ToolbarToggle: ToolbarItem, BarWritten, ItemElement, ToggleElement, TextAndIconElement, BarButtonElement, BorderElement,
    TextColorElement, FontElement, PaddingElement {
    /// The node this item describes.
    public var node: Node

    /// The group it stands in alone, which its placement is written on.
    var alone = Node(contract: ToolbarGroupContract.self)

    /// Whether it stands on no bar: the toggle it was made of was written with what a bar cannot honor.
    var refused = false

    /// The item a `Toggle` written on a bar is: its words, its value, who it is and the look a bar's item wears -
    /// made by a host or a conformance case as an application's bar makes it.
    public init(projecting toggle: Toggle) {
        let item = toggle.entry(on: Node(contract: ToolbarToggleContract.self))
        node = item.made
        refused = item.refused
    }

    /// An item captioned `text`, standing on as `isOn` says. One-way: the
    /// turn goes nowhere without `.onToggled`.
    public init(_ text: String, isOn: Bool) {
        node = Node(contract: ToolbarToggleContract.self)
        node.barStanding = BarStanding(author: ToggleContract.nodeType)
        node.write(TextElementContract.text, text)
        node.write(ToggleElementContract.isOn, isOn)
    }

    /// An item captioned `text`, standing on as the state holds; choosing it
    /// turns the state over.
    public init(_ text: String, isOn: Binding<Bool>) {
        self.init(text, isOn: false)
        node.readsWhenDescribed(writing: ToggleElementContract.isOn.token) { $0.write(ToggleElementContract.isOn, isOn.wrappedValue) }
        node.addHandler(ToggleElementContract.toggled.token) {
            if let turned = EventBuffer.current.value()?.bool { isOn.wrappedValue = turned }
        }
    }

    /// The item as its bar holds it.
    var barItem: BarItem { BarItem(node: node, alone: alone, refused: refused) }

    /// Who this item is among the others of its declaration, so an item
    /// inserted in the middle is matched to itself rather than to whichever
    /// stood there.
    public func id(_ value: some Hashable) -> Modified {
        var copy = self
        copy.node.identify(value)
        return copy
    }

    /// Where the item stands, each part of it only where said: the pane of
    /// its sidebar view it stands over - by default its declarer's - the edge of
    /// the bar or its overflow, and its order among the others there, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> Modified {
        var copy = self
        copy.alone.place(pane, at: position, order: order)
        return copy
    }

    /// Whether it hides with its sidebar view's sidebar rather than move to the
    /// start of the detail's part while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> Modified {
        var copy = self
        copy.alone.write(ToolbarGroupContract.hidesWithSidebar, value)
        return copy
    }

}
