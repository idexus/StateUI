// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Collects the entries of a menu written as consecutive statements: a
/// `Button` or a `Link`, the menu's command, a `Toggle` or a `Picker`, a
/// choice, a `Text` heading a section, a `Menu` opening one level down and a
/// `Separator`, the line between them.
///
///     Menu("View") {
///         Button("Zoom in") { zoom(+1) }
///         Separator()
///
///         if canReset {
///             Button("Actual size") { zoom(0) }
///         }
///     }
///
/// An `if`, an `if/else` and an array of items work in one, and a plain `for`
/// does not. An entry is matched by its `.id()` and otherwise by its position,
/// so an entry beside an `if`, and each of a list of entries that changes,
/// wants an id.
@resultBuilder
@MainActor
public enum MenuBuilder {
    /// An entry a host or a conformance case made; an application writes a `Button`.
    @_spi(Host) public static func buildExpression(_ expression: MenuItem) -> MenuEntries {
        MenuEntries([expression.node])
    }

    /// A setting's entry a host or a conformance case made; an application writes a `Toggle`.
    @_spi(Host) public static func buildExpression(_ expression: MenuToggle) -> MenuEntries {
        MenuEntries([expression.node])
    }

    /// A command written as a view: the menu's own for it. What a menu cannot honor keeps it out, said by name.
    public static func buildExpression(_ expression: Button) -> MenuEntries {
        let entry = Button.menuEntry(expression)
        return MenuEntries(entry.refused ? [] : [entry.made])
    }

    /// Several commands written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Button]) -> MenuEntries {
        MenuEntries(expression.map(Button.menuEntry).filter { !$0.refused }.map(\.made))
    }

    /// A link written as a view: the menu's command opening its address. What a menu cannot honor keeps it out,
    /// said by name.
    public static func buildExpression(_ expression: Link) -> MenuEntries {
        let entry = Link.menuEntry(expression)
        return MenuEntries(entry.refused ? [] : [entry.made])
    }

    /// Several links written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Link]) -> MenuEntries {
        MenuEntries(expression.map(Link.menuEntry).filter { !$0.refused }.map(\.made))
    }

    /// Menus opening one level down, from something that already produced a list.
    public static func buildExpression(_ expression: [Menu]) -> MenuEntries {
        MenuEntries(expression.map(Menu.submenu).filter { !$0.refused }.map(\.made))
    }

    /// A setting written as a view: the menu's entry for it, standing checked or not. What a menu cannot honor
    /// keeps it out, said by name.
    public static func buildExpression(_ expression: Toggle) -> MenuEntries {
        let entry = MenuToggle(projecting: expression)
        return MenuEntries(entry.refused ? [] : [entry.node])
    }

    /// Several settings written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Toggle]) -> MenuEntries {
        MenuEntries(expression.map(MenuToggle.init(projecting:)).filter { !$0.refused }.map(\.node))
    }

    /// A picker: its options standing in the menu as one group, the selected one checked - no submenu; a submenu
    /// holding a choice is a `Menu` holding the picker.
    public static func buildExpression(_ expression: Picker) -> MenuEntries {
        let group = expression.menuGroup()
        return MenuEntries(group.refused ? [] : [group.made])
    }

    /// Several pickers written as views, from something that already produced a list: a group each.
    public static func buildExpression(_ expression: [Picker]) -> MenuEntries {
        MenuEntries(expression.map { $0.menuGroup() }.filter { !$0.refused }.map(\.made))
    }

    /// Words: the heading of the section they start - a line parts it from the entries before, and the entries after
    /// it, to the next line, are its own; nobody chooses them.
    public static func buildExpression(_ expression: Text) -> MenuEntries {
        let heading = expression.menuHeading()
        return MenuEntries(heading.refused ? [] : [heading.made])
    }

    /// Several headings written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Text]) -> MenuEntries {
        MenuEntries(expression.map { $0.menuHeading() }.filter { !$0.refused }.map(\.made))
    }

    /// A menu opening one level down.
    public static func buildExpression(_ expression: Menu) -> MenuEntries {
        let submenu = Menu.submenu(expression)
        return MenuEntries(submenu.refused ? [] : [submenu.made])
    }

    /// A line between entries: the menu's own, which keeps the separator's `.id()` and nothing else written on
    /// it; none for a separator hidden for good.
    public static func buildExpression(_ expression: Separator) -> MenuEntries {
        MenuEntries(expression.hiddenForGood ? [] : [expression.menuLine])
    }

    /// Inserts the entries returned by another `@MenuBuilder` function in declaration order.
    public static func buildExpression(_ expression: MenuEntries) -> MenuEntries {
        expression
    }

    /// Several entries a host or a conformance case made, from something that already produced a list.
    @_spi(Host) public static func buildExpression(_ expression: [MenuItem]) -> MenuEntries {
        MenuEntries(expression.map(\.node))
    }

    /// Several settings' entries a host or a conformance case made, from something that already produced a list.
    @_spi(Host) public static func buildExpression(_ expression: [MenuToggle]) -> MenuEntries {
        MenuEntries(expression.map(\.node))
    }

    /// The statements of the closure, in the order they are written.
    public static func buildBlock(_ components: MenuEntries...) -> MenuEntries {
        MenuEntries(components.flatMap(\.nodes))
    }

    /// An `if` without an `else`.
    public static func buildOptional(_ component: MenuEntries?) -> MenuEntries {
        component ?? MenuEntries([])
    }

    /// The `if` branch of an if/else.
    public static func buildEither(first component: MenuEntries) -> MenuEntries {
        component
    }

    /// The `else` branch.
    public static func buildEither(second component: MenuEntries) -> MenuEntries {
        component
    }
}

/// The entries a `MenuBuilder` collected, in the order they were written - what a menu, a context menu and a
/// button's menu hold.
@MainActor
public struct MenuEntries {
    /// The entries' nodes, in order.
    let nodes: [Node]

    init(_ nodes: [Node]) {
        self.nodes = nodes
    }
}
