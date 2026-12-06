// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A `Menu` given its place on a bar - what `.placement` and `.hidesWithSidebar` make of it. It takes what the menu
/// takes, in any order: each modifier is written on the menu, which the bar's builder makes its button of once, its
/// place beside it, its click opening the menu. What a view alone takes is the menu's before its place.
///
///     .toolbar {
///         Menu("Export") { Button("As text") { export() } }
///             .placement(at: .overflow)
///             .isEnabled(hasText)
///     }
public struct PlacedMenu: VisualElement, TextualElement, LetterSpacingElement, FontElement, PaddingElement,
    BorderElement, TextAndIconElement, PressElement, LineBreakElement {
    /// The menu's node, which every modifier writes on as it would before its place.
    public var node: Node

    /// Where it stands: its group of one, its placement written on it.
    var place = Node(contract: ToolbarGroupContract.self)

    /// The look a bar's item wears, by its key, where one was said.
    var barStyle: StyleKey<ToolbarButton>??

    /// `menu`, placed.
    init(_ menu: Menu) {
        node = menu.node
    }

    /// The menu it stands for, as written.
    var menu: Menu { Menu(made: node) }

    /// The bar's button opening it: the menu made a bar's - said once where something written on it was left out or
    /// keeps it off - its look there and its place.
    @MainActor
    var item: ToolbarButton {
        var item = ToolbarButton(projecting: menu)
        if let barStyle { item = item.style(barStyle) }
        item.alone.properties.merge(place.properties) { _, said in said }
        return item
    }

    /// Who this menu is among the others, as `Menu.id(_:)`.
    public func id(_ value: some Hashable) -> PlacedMenu {
        with(menu.id(value))
    }

    /// The platform's menu it joins on the menu bar, as `Menu.joins(_:)`.
    public func joins(_ menu: StandardMenu) -> PlacedMenu {
        with(self.menu.joins(menu))
    }

    /// The menu a held press or the other mouse button opens, as `View.contextMenu(_:)` - on a bar, where its click
    /// opens its own menu, left out, which is said.
    public func contextMenu(@MenuBuilder _ items: () -> MenuEntries) -> PlacedMenu {
        with(menu.contextMenu(items))
    }

    /// Whether the button opening it shows the arrow saying its click opens a menu, as `Menu.showsMenuArrow(_:)`.
    public func showsMenuArrow(_ value: Bool) -> PlacedMenu {
        with(menu.showsMenuArrow(value))
    }

    /// Its picture, as `Menu.icon(_:)`.
    public func icon(_ value: ImageSource) -> PlacedMenu {
        with(menu.icon(value))
    }

    /// The look a bar's item wears, by its key; nil for the bar's own. Placed, its style is the bar's: a page's
    /// buttons' key is said before its place, and a bar leaves it out.
    public func style(_ key: StyleKey<ToolbarButton>?) -> PlacedMenu {
        var copy = self
        copy.barStyle = .some(key)
        return copy
    }

    /// Where it stands, each part only where said: the pane of its sidebar view, the edge of the bar or its overflow -
    /// where it is a submenu under its words - and its order among the others there, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> PlacedMenu {
        var copy = self
        copy.place.place(pane, at: position, order: order)
        return copy
    }

    /// Whether it hides with its sidebar view's sidebar rather than move to the start of the detail's part while the
    /// sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> PlacedMenu {
        var copy = self
        copy.place.write(ToolbarGroupContract.hidesWithSidebar, value)
        return copy
    }

    /// Itself, the menu written as `menu` says.
    private func with(_ menu: Menu) -> PlacedMenu {
        var copy = self
        copy.node = menu.node
        return copy
    }
}
