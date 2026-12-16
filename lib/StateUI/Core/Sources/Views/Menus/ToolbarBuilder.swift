// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The groups of a toolbar in declaration order. A lone item forms its own group.
public struct ToolbarContent {
    let groups: [Node]
}

/// Collects a toolbar's items and groups written as consecutive statements.
///
///     .toolbar {
///         Button("Add") { add() }
///
///         if canShare {
///             Button("Share") { share() }
///         }
///     }
///
/// An `if`, an `if/else` and an array work in one, and a plain `for` does
/// not. An item is matched by its `.id()` and otherwise by its position, so
/// an item beside an `if` wants an id.
@resultBuilder @MainActor
public enum ToolbarBuilder {
    /// Inserts a fragment written with `@ToolbarBuilder` without changing its grouping.
    public static func buildExpression(_ expression: ToolbarContent) -> ToolbarContent {
        expression
    }


    /// An item standing alone.
    public static func buildExpression(_ expression: some ToolbarItem) -> ToolbarContent {
        ToolbarContent(groups: expression.standingAlone)
    }

    /// Items, each standing alone.
    public static func buildExpression(_ expression: [some ToolbarItem]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { item in item.standingAlone })
    }

    /// A menu written as a view: the bar's button opening it. What a bar cannot honor keeps it off, said by name.
    public static func buildExpression(_ expression: Menu) -> ToolbarContent {
        ToolbarContent(groups: ToolbarButton(projecting: expression).standingAlone)
    }

    /// Several menus written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Menu]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in ToolbarButton(projecting: written).standingAlone })
    }

    /// An action written as a view: the bar's own for it. What a bar cannot honor keeps it off, said by name.
    public static func buildExpression(_ expression: Button) -> ToolbarContent {
        ToolbarContent(groups: ToolbarButton(projecting: expression).standingAlone)
    }

    /// Several actions written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Button]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in ToolbarButton(projecting: written).standingAlone })
    }

    /// A link written as a view: the bar's action opening its address. What a bar cannot honor keeps it off, said
    /// by name.
    public static func buildExpression(_ expression: Link) -> ToolbarContent {
        ToolbarContent(groups: ToolbarButton(projecting: expression).standingAlone)
    }

    /// Several links written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Link]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in ToolbarButton(projecting: written).standingAlone })
    }

    /// A link given its place: the bar's action opening its address, standing where it says.
    public static func buildExpression(_ expression: PlacedLink) -> ToolbarContent {
        ToolbarContent(groups: expression.item.standingAlone)
    }

    /// Several links given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedLink]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { placed in placed.item.standingAlone })
    }

    /// An action given its place: the bar's own for it, standing where it says.
    public static func buildExpression(_ expression: PlacedButton) -> ToolbarContent {
        ToolbarContent(groups: expression.item.standingAlone)
    }

    /// Several actions given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedButton]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { placed in placed.item.standingAlone })
    }

    /// A menu given its place: the bar's button opening it, standing where it says.
    public static func buildExpression(_ expression: PlacedMenu) -> ToolbarContent {
        ToolbarContent(groups: expression.item.standingAlone)
    }

    /// Several menus given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedMenu]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { placed in placed.item.standingAlone })
    }

    /// A picker shows its selection on a toolbar button and its choices in the button's menu.
    public static func buildExpression(_ expression: Picker) -> ToolbarContent {
        ToolbarContent(groups: ToolbarButton(projecting: expression).standingAlone)
    }

    /// Several pickers written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Picker]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in ToolbarButton(projecting: written).standingAlone })
    }

    /// A search field: on a page's bar the bar's search, standing where its platform stands one, its text the state's
    /// as in content.
    public static func buildExpression(_ expression: SearchField) -> ToolbarContent {
        ToolbarContent(groups: ToolbarSearchField(projecting: expression).standingAlone)
    }

    /// A setting written as a view, standing alone: the bar's two-state item for it.
    public static func buildExpression(_ expression: Toggle) -> ToolbarContent {
        ToolbarContent(groups: ToolbarToggle(projecting: expression).standingAlone)
    }

    /// Settings written as views, each standing alone.
    public static func buildExpression(_ expression: [Toggle]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in ToolbarToggle(projecting: written).standingAlone })
    }

    /// A setting given its place: the bar's two-state item for it, standing where it says.
    public static func buildExpression(_ expression: PlacedToggle) -> ToolbarContent {
        ToolbarContent(groups: expression.item.standingAlone)
    }

    /// Several settings given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedToggle]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { placed in placed.item.standingAlone })
    }

    /// Words standing alone: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Text) -> ToolbarContent {
        ToolbarContent(groups: ToolbarLabel(expression).standingAlone)
    }

    /// Words, each standing alone.
    public static func buildExpression(_ expression: [Text]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in ToolbarLabel(written).standingAlone })
    }

    /// Words with their picture standing alone: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Label) -> ToolbarContent {
        ToolbarContent(groups: expression.barLabel.standingAlone)
    }

    /// Words with their pictures, each standing alone.
    public static func buildExpression(_ expression: [Label]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in written.barLabel.standingAlone })
    }

    /// Room on the bar, in a group of its own: the bar's flexible space, or given a `.width`, its fixed space of
    /// that width; it keeps the spacer's `.id()` and nothing else written on it.
    public static func buildExpression(_ expression: Spacer) -> ToolbarContent {
        ToolbarContent(groups: expression.barSpace)
    }

    /// Rooms, each in a group of its own.
    public static func buildExpression(_ expression: [Spacer]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { written in written.barSpace })
    }

    /// A group.
    public static func buildExpression(_ expression: ToolbarGroup) -> ToolbarContent {
        ToolbarContent(groups: expression.node.children.isEmpty ? [] : [expression.node])
    }

    /// Groups, in order.
    public static func buildExpression(_ expression: [ToolbarGroup]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { group in group.node.children.isEmpty ? [] : [group.node] })
    }

    /// The statements of the closure, in the order they are written.
    public static func buildBlock(_ components: ToolbarContent...) -> ToolbarContent {
        ToolbarContent(groups: components.flatMap(\.groups))
    }

    /// An `if` without an `else`.
    public static func buildOptional(_ component: ToolbarContent?) -> ToolbarContent {
        component ?? ToolbarContent(groups: [])
    }

    /// The `if` branch of an if/else.
    public static func buildEither(first component: ToolbarContent) -> ToolbarContent {
        component
    }

    /// The `else` branch.
    public static func buildEither(second component: ToolbarContent) -> ToolbarContent {
        component
    }
}

/// The items of a toolbar group in reading order.
public struct ToolbarGroupContent {
    /// The items' nodes.
    let items: [Node]
}

/// Collects a `ToolbarGroup`'s items: items only, so a group holds no group.
@resultBuilder @MainActor
public enum ToolbarGroupBuilder {
    /// Inserts a fragment written with `@ToolbarGroupBuilder` without changing its grouping.
    public static func buildExpression(_ expression: ToolbarGroupContent) -> ToolbarGroupContent {
        expression
    }


    /// A single item written as a statement.
    public static func buildExpression(_ expression: some ToolbarItem) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.held)
    }

    /// Several, from something that already produced a list.
    public static func buildExpression(_ expression: [some ToolbarItem]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap(\.held))
    }

    /// A menu written as a view: the bar's button opening it. What a bar cannot honor keeps it out, said by name.
    public static func buildExpression(_ expression: Menu) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held)
    }

    /// Several menus written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Menu]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held })
    }

    /// An action written as a view: the bar's own for it. What a bar cannot honor keeps it out, said by name.
    public static func buildExpression(_ expression: Button) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held)
    }

    /// Several actions written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Button]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held })
    }

    /// A link written as a view: the bar's action opening its address. What a bar cannot honor keeps it out, said
    /// by name.
    public static func buildExpression(_ expression: Link) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held)
    }

    /// Several links written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Link]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held })
    }

    /// A picker written as a view: the bar's button saying the selected value, its options in its menu.
    public static func buildExpression(_ expression: Picker) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held)
    }

    /// Several pickers written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Picker]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held })
    }

    /// A link given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedLink) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held)
    }

    /// Several links given their places, in the group: their own places left out, said.
    public static func buildExpression(_ expression: [PlacedLink]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held })
    }

    /// An action given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedButton) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held)
    }

    /// Several actions given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedButton]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held })
    }

    /// A menu given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedMenu) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held)
    }

    /// Several menus given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedMenu]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held })
    }

    /// A setting written as a view, in the group: the bar's two-state item for it.
    public static func buildExpression(_ expression: Toggle) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarToggle(projecting: expression).held)
    }

    /// Settings written as views, several, from something that already produced a list.
    public static func buildExpression(_ expression: [Toggle]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarToggle(projecting: $0).held })
    }

    /// A setting given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedToggle) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held)
    }

    /// Several settings given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedToggle]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held })
    }

    /// Words in the group: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Text) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarLabel(expression).held)
    }

    /// Words, several, from something that already produced a list.
    public static func buildExpression(_ expression: [Text]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarLabel($0).held })
    }

    /// Words with their picture in the group: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Label) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.barLabel.held)
    }

    /// Words with their pictures, several, from something that already produced a list.
    public static func buildExpression(_ expression: [Label]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap(\.barLabel.held))
    }

    /// The statements of the closure, in the order they are written.
    public static func buildBlock(_ components: ToolbarGroupContent...) -> ToolbarGroupContent {
        ToolbarGroupContent(items: components.flatMap(\.items))
    }

    /// An `if` without an `else`.
    public static func buildOptional(_ component: ToolbarGroupContent?) -> ToolbarGroupContent {
        component ?? ToolbarGroupContent(items: [])
    }

    /// The `if` branch of an if/else.
    public static func buildEither(first component: ToolbarGroupContent) -> ToolbarGroupContent {
        component
    }

    /// The `else` branch.
    public static func buildEither(second component: ToolbarGroupContent) -> ToolbarGroupContent {
        component
    }
}
