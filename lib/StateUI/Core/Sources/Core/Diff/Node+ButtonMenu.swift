// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A button is made as its menu and the opening it says make it open; another opening is another element.
// Design: docs/design/views/controls.md#a-buttons-menu

extension Node {
    /// How a host makes this element open its menu where it is a button; none for anything else.
    var menuOpening: MenuOpening {
        guard type == .button else { return .none }
        return MenuOpening(
            holdsMenu: children.contains { $0.type == .buttonMenu }, written: properties[.menuOpening])
    }
}

extension Node {
    /// The form this element stands in where it is a button - a link where it says so; a button's for anything else.
    /// Design: docs/design/views/controls.md#a-buttons-form
    nonisolated var buttonKind: ButtonKind {
        guard type == .button else { return .button }
        return properties[ButtonContract.kind.token].flatMap(ButtonKind.init(memberValue:)) ?? .button
    }

    /// Whether this element is a button holding an address, written or from a state: a link, in either form.
    var holdsAddress: Bool {
        type == .button && (properties[.address] != nil || driven[.address] != nil)
    }

    /// The type a style of this element is filed under: a link's for a button in a link's form, else its own.
    /// Design: docs/design/views/styles.md#a-links-look
    nonisolated var styleTarget: NodeType {
        buttonKind == .link ? Self.linkStyle : type
    }

    /// The name a link's styles are filed under - no node's type: a link is a button's node.
    nonisolated static let linkStyle: NodeType = "Link"
}

extension RenderedNode {
    /// How the host made this element open its menu where it is a button; none for anything else.
    var menuOpening: MenuOpening {
        guard type == .button else { return .none }
        return MenuOpening(
            holdsMenu: children.contains { $0.type == .buttonMenu }, written: properties[.menuOpening])
    }

    /// Whether the host made this element a button holding an address, written or from a state: a link.
    var holdsAddress: Bool {
        type == .button && (properties[.address] != nil || driven[.address] != nil)
    }
}
