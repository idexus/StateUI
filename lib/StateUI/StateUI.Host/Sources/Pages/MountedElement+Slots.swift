// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Which element's view shows an element, and which children a layout places, the same on every host.
/// Design: docs/design/host/pages.md#slots
extension MountedElement {
    /// The element whose view shows this one: itself where it presents a view, else the first it places that does.
    public var presentingElement: MountedElement? {
        !isViewless && native.presentsView ? self : arrangedChildren.lazy.compactMap(\.presentingElement).first
    }

    /// The element a control stands as its content, in place of its words and picture: the first under its content's
    /// slot that shows a view of its own; nil for a control showing its words.
    /// Design: docs/design/host/tree.md#a-controls-content
    public var controlContent: MountedElement? {
        children.first { $0.type == .controlContent }?.children.lazy.compactMap(\.presentingElement).first
    }

    /// The children a layout places: all of them but what is declared on this element - a toolbar, a
    /// menu - which furnishes the chrome and stands in none of its room; an anchor's stand in its place.
    /// Design: docs/design/host/pages.md#an-anchor-stands-as-what-it-holds
    public var arrangedChildren: [MountedElement] {
        children.flatMap { child in
            NodeType.slotTypes.contains(child.type) ? [] : child.type == .anchor ? child.arrangedChildren : [child]
        }
    }

    /// The element standing in this one's place among its parent's arranged children: what an anchor holds, else
    /// this one.
    public var placed: MountedElement? {
        type == .anchor ? arrangedChildren.first : self
    }

    /// The id this element has where it stands among its parent's children: that of the anchor holding it, else its own. Two
    /// views in anchors of their own may share a name.
    public var placedID: ElementID {
        var child = self
        while let holder = child.parent, holder.type == .anchor { child = holder }
        return child.id
    }

    /// The element placing this one among its arranged children: its parent, past an anchor standing between.
    public var placingParent: MountedElement? {
        guard let parent else { return nil }
        return parent.type == .anchor ? parent.placingParent : parent
    }
}
