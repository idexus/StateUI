// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One entry in a menu, which acts when chosen: what a `Button` written in a menu is. A setting's entry, standing
/// checked or not, is a `MenuToggle`.
@_spi(Host) public struct MenuItem: Element, ItemElement, ActionElement {
    /// The node this entry describes.
    public var node: Node

    /// An entry captioned `text`, made by a host or a conformance case; an application writes a `Button` in its menu.
    @_spi(Host) public init(_ text: String) {
        node = Node(contract: MenuItemContract.self)
        node.write(TextElementContract.text, text)
    }

    /// Who this entry is among the menu's others, so it stays matched to itself
    /// when the entries around it come and go; without one it is matched by
    /// position. On the menu bar an entry with the id of an entry in the menu
    /// declared around it stands in that entry's place.
    public func id(_ value: some Hashable) -> Modified {
        modified { $0.identify(value) }
    }
}

extension MenuItem {
    /// The entry standing for a button elsewhere - a panel's tool in its group's `…`: the button as a menu's
    /// command, what a menu cannot honor dropped with nothing said; nil for a button not shown or with no words, and
    /// for any other view.
    /// Design: docs/design/views/builders.md#a-button-in-a-menu
    @MainActor
    init?(mirroring button: Node) {
        guard button.type == ButtonContract.nodeType else { return nil }
        let fresh = Node(contract: MenuItemContract.self)
        let made = Button.entry(of: button, on: fresh)
        guard !made.hidden, !made.wordless else { return nil }
        node = made.made
        // The id stays the tool's, where it stands; the entry is who it is by its place in the menu.
        node.identity = fresh.identity
    }
}
