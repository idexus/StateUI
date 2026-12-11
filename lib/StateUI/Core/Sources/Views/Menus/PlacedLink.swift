// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A `Link` given its place on a bar - what `.placement` and `.hidesWithSidebar` make of it. It takes what the link
/// takes, in any order: each modifier is written on the link, which the bar's builder makes its action of once, its
/// place beside it. What a view alone takes - a gesture, a handle, a page's furniture - is the link's before its
/// place, and keeps it off a bar.
///
///     .toolbar {
///         Link("Documentation", address: "https://www.swift.org/documentation")
///             .placement(at: .overflow)
///     }
public struct PlacedLink: VisualElement, TextualElement, LetterSpacingElement, FontElement, PaddingElement,
    BorderElement, ContentModeElement, ButtonProperties, IconPlacementElement, TextAndIconElement, PressElement,
    ShortcutElement, LineBreakElement, ClickElement {
    /// The link's node, which every modifier writes on as it would before its place.
    public var node: Node

    /// Where it stands: its group of one, its placement written on it.
    var place = Node(contract: ToolbarGroupContract.self)

    /// `link`, placed.
    init(_ link: Link) {
        node = link.node
    }

    /// The link it stands for, as written.
    var link: Link {
        var link = Link()
        link.node = node
        return link
    }

    /// The bar's action it is: the link made a bar's - said once where something written on it was left out or
    /// keeps it off - its look there and its place.
    @MainActor
    var item: ToolbarButton {
        var item = ToolbarButton(projecting: link)
        item.alone.properties.merge(place.properties) { _, said in said }
        return item
    }

    /// The form it takes on a page, as `Link.kind(_:)`: a bar's action stands in the bar's own form.
    public func kind(_ kind: ButtonKind) -> PlacedLink {
        with(link.kind(kind))
    }

    /// The keyed style it wears, as `Link.style(_:)`: on a bar the one its key names, else the look of the bar's actions
    /// (`.toolbarButton`); nil for theirs.
    public func style(_ key: StyleKey<Link>?) -> PlacedLink {
        with(link.style(key))
    }

    /// What changes while it is in a state, as `Link.controlState(_:_:)`.
    public func controlState(
        _ state: ControlState<Link>,
        _ setters: (Styling<Link, StyleScope.InControlState>) -> Styling<Link, StyleScope.InControlState>
    ) -> PlacedLink {
        with(link.controlState(state, setters))
    }

    /// A state it is heard entering, as `Link.controlState(_:)`.
    public func controlState(_ state: ControlState<Link>) -> PlacedLink {
        with(link.controlState(state))
    }

    /// The menu a held press or the other mouse button opens, as `View.contextMenu(_:)`: on a bar, the menu its
    /// held press opens.
    public func contextMenu(@MenuBuilder _ items: () -> MenuEntries) -> PlacedLink {
        with(link.contextMenu(items))
    }

    /// Where it stands, each part only where said: the pane of its sidebar view, the edge of the bar or its overflow,
    /// and its order among the others there, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> PlacedLink {
        var copy = self
        copy.place.place(pane, at: position, order: order)
        return copy
    }

    /// Whether it hides with its sidebar view's sidebar rather than move to the start of the detail's part while the
    /// sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> PlacedLink {
        var copy = self
        copy.place.write(ToolbarGroupContract.hidesWithSidebar, value)
        return copy
    }

    /// Itself, the link written as `link` says.
    private func with(_ link: Link) -> PlacedLink {
        var copy = self
        copy.node = link.node
        return copy
    }
}
