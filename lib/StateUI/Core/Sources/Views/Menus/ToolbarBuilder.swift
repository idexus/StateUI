// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// What a `.toolbar { }` or a workspace's `.panelToolbar { }` declares, statement by statement: on a page's bar its
/// groups, a lone item standing in one of its own; in a panel's header its tools as written.
/// Design: docs/design/views/builders.md#one-builder-two-bars
public struct ToolbarContent {
    /// One statement, as each context makes it.
    struct Statement {
        /// What it stands as on a page's bar: its groups.
        let bar: @MainActor () -> [Node]

        /// What it stands as in a panel's header: the views written.
        let header: @MainActor () -> [Node]
    }

    /// The statements, in the order written.
    let statements: [Statement]

    /// The groups a page's bar holds, in the order declared.
    @MainActor var groups: [Node] { statements.flatMap { $0.bar() } }

    /// The tools a panel's header holds, in the order written.
    @MainActor var tools: [Node] { statements.flatMap { $0.header() } }

    init(_ statements: [Statement]) {
        self.statements = statements
    }

    init(bar: @escaping @MainActor () -> [Node], header: @escaping @MainActor () -> [Node]) {
        statements = [Statement(bar: bar, header: header)]
    }

    /// What is said, once, where a panel's header leaves a bar's place out: it stands its tools in their order.
    static let placeLeftOutOfAHeader =
        "A panel's header stands its tools in their order: the place written on one for a page's bar was left out"

    /// What is said, once, of a bar's own item written in a panel's header, which stands none.
    static let barItemOutOfAHeader =
        "A ToolbarButton, a ToolbarToggle or a ToolbarLabel stands on a page's bar alone: in a panel's header, "
            + "write the Button, the Toggle or the Text it stands for"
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
    /// An item standing alone.
    public static func buildExpression(_ expression: some ToolbarItem) -> ToolbarContent {
        ToolbarContent(bar: { expression.standingAlone }, header: { complain(ToolbarContent.barItemOutOfAHeader); return [] })
    }

    /// Items, each standing alone.
    public static func buildExpression(_ expression: [some ToolbarItem]) -> ToolbarContent {
        ToolbarContent(expression.map { item in .init(bar: { item.standingAlone }, header: { complain(ToolbarContent.barItemOutOfAHeader); return [] }) })
    }

    /// A menu written as a view: the bar's button opening it. What a bar cannot honor keeps it off, said by name.
    public static func buildExpression(_ expression: Menu) -> ToolbarContent {
        ToolbarContent(bar: { ToolbarButton(projecting: expression).standingAlone }, header: { expression.nodes })
    }

    /// Several menus written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Menu]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { ToolbarButton(projecting: written).standingAlone }, header: { written.nodes }) })
    }

    /// An action written as a view: the bar's own for it. What a bar cannot honor keeps it off, said by name.
    public static func buildExpression(_ expression: Button) -> ToolbarContent {
        ToolbarContent(bar: { ToolbarButton(projecting: expression).standingAlone }, header: { expression.nodes })
    }

    /// Several actions written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Button]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { ToolbarButton(projecting: written).standingAlone }, header: { written.nodes }) })
    }

    /// A link written as a view: the bar's action opening its address. What a bar cannot honor keeps it off, said
    /// by name.
    public static func buildExpression(_ expression: Link) -> ToolbarContent {
        ToolbarContent(bar: { ToolbarButton(projecting: expression).standingAlone }, header: { expression.nodes })
    }

    /// Several links written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Link]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { ToolbarButton(projecting: written).standingAlone }, header: { written.nodes }) })
    }

    /// A link given its place: the bar's action opening its address, standing where it says.
    public static func buildExpression(_ expression: PlacedLink) -> ToolbarContent {
        ToolbarContent(bar: { expression.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [expression.node] })
    }

    /// Several links given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedLink]) -> ToolbarContent {
        ToolbarContent(expression.map { placed in .init(bar: { placed.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [placed.node] }) })
    }

    /// An action given its place: the bar's own for it, standing where it says.
    public static func buildExpression(_ expression: PlacedButton) -> ToolbarContent {
        ToolbarContent(bar: { expression.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [expression.node] })
    }

    /// Several actions given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedButton]) -> ToolbarContent {
        ToolbarContent(expression.map { placed in .init(bar: { placed.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [placed.node] }) })
    }

    /// A menu given its place: the bar's button opening it, standing where it says.
    public static func buildExpression(_ expression: PlacedMenu) -> ToolbarContent {
        ToolbarContent(bar: { expression.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [expression.node] })
    }

    /// Several menus given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedMenu]) -> ToolbarContent {
        ToolbarContent(expression.map { placed in .init(bar: { placed.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [placed.node] }) })
    }

    /// A picker: on a bar its button saying the selected value, its options in its menu; in a panel's header the picker
    /// itself, as written.
    public static func buildExpression(_ expression: Picker) -> ToolbarContent {
        ToolbarContent(bar: { ToolbarButton(projecting: expression).standingAlone }, header: { expression.nodes })
    }

    /// Several pickers written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Picker]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { ToolbarButton(projecting: written).standingAlone }, header: { written.nodes }) })
    }

    /// A search field: on a page's bar the bar's search, standing where its platform stands one, its text the state's
    /// as in content; in a panel's header the field itself, as written.
    public static func buildExpression(_ expression: SearchField) -> ToolbarContent {
        ToolbarContent(bar: { ToolbarSearchField(projecting: expression).standingAlone }, header: { expression.nodes })
    }

    /// A setting written as a view, standing alone: the bar's two-state item for it.
    public static func buildExpression(_ expression: Toggle) -> ToolbarContent {
        ToolbarContent(bar: { ToolbarToggle(projecting: expression).standingAlone }, header: { expression.nodes })
    }

    /// Settings written as views, each standing alone.
    public static func buildExpression(_ expression: [Toggle]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { ToolbarToggle(projecting: written).standingAlone }, header: { written.nodes }) })
    }

    /// A setting given its place: the bar's two-state item for it, standing where it says.
    public static func buildExpression(_ expression: PlacedToggle) -> ToolbarContent {
        ToolbarContent(bar: { expression.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [expression.node] })
    }

    /// Several settings given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedToggle]) -> ToolbarContent {
        ToolbarContent(expression.map { placed in .init(bar: { placed.item.standingAlone }, header: { complain(ToolbarContent.placeLeftOutOfAHeader); return [placed.node] }) })
    }

    /// Words standing alone: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Text) -> ToolbarContent {
        ToolbarContent(bar: { ToolbarLabel(expression).standingAlone }, header: { expression.nodes })
    }

    /// Words, each standing alone.
    public static func buildExpression(_ expression: [Text]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { ToolbarLabel(written).standingAlone }, header: { written.nodes }) })
    }

    /// Words with their picture standing alone: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Label) -> ToolbarContent {
        ToolbarContent(bar: { expression.barLabel.standingAlone }, header: { expression.nodes })
    }

    /// Words with their pictures, each standing alone.
    public static func buildExpression(_ expression: [Label]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { written.barLabel.standingAlone }, header: { written.nodes }) })
    }

    /// Room on the bar, in a group of its own: the bar's flexible space, or given a `.width`, its fixed space of
    /// that width; it keeps the spacer's `.id()` and nothing else written on it.
    public static func buildExpression(_ expression: Spacer) -> ToolbarContent {
        ToolbarContent(bar: { expression.barSpace }, header: { expression.nodes })
    }

    /// Rooms, each in a group of its own.
    public static func buildExpression(_ expression: [Spacer]) -> ToolbarContent {
        ToolbarContent(expression.map { written in .init(bar: { written.barSpace }, header: { written.nodes }) })
    }

    /// A group.
    public static func buildExpression(_ expression: ToolbarGroup) -> ToolbarContent {
        ToolbarContent(bar: { expression.node.children.isEmpty ? [] : [expression.node] }, header: { expression.tools })
    }

    /// Groups, in order.
    public static func buildExpression(_ expression: [ToolbarGroup]) -> ToolbarContent {
        ToolbarContent(expression.map { group in .init(bar: { group.node.children.isEmpty ? [] : [group.node] }, header: { group.tools }) })
    }

    /// The statements of the closure, in the order they are written.
    public static func buildBlock(_ components: ToolbarContent...) -> ToolbarContent {
        ToolbarContent(components.flatMap(\.statements))
    }

    /// An `if` without an `else`.
    public static func buildOptional(_ component: ToolbarContent?) -> ToolbarContent {
        component ?? ToolbarContent([])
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

/// What a `ToolbarGroup` holds: its items, in reading order - as a page's bar holds them, and as written for a panel's
/// header.
public struct ToolbarGroupContent {
    /// The items' nodes.
    let items: [Node]

    /// The views written, which a panel's header stands.
    var tools: [Node] = []
}

/// Collects a `ToolbarGroup`'s items: items only, so a group holds no group.
@resultBuilder @MainActor
public enum ToolbarGroupBuilder {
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
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held, tools: expression.nodes)
    }

    /// Several menus written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Menu]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held }, tools: expression.flatMap(\.nodes))
    }

    /// An action written as a view: the bar's own for it. What a bar cannot honor keeps it out, said by name.
    public static func buildExpression(_ expression: Button) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held, tools: expression.nodes)
    }

    /// Several actions written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Button]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held }, tools: expression.flatMap(\.nodes))
    }

    /// A link written as a view: the bar's action opening its address. What a bar cannot honor keeps it out, said
    /// by name.
    public static func buildExpression(_ expression: Link) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held, tools: expression.nodes)
    }

    /// Several links written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Link]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held }, tools: expression.flatMap(\.nodes))
    }

    /// A picker written as a view: the bar's button saying the selected value, its options in its menu.
    public static func buildExpression(_ expression: Picker) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarButton(projecting: expression).held, tools: expression.nodes)
    }

    /// Several pickers written as views, from something that already produced a list.
    public static func buildExpression(_ expression: [Picker]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarButton(projecting: $0).held }, tools: expression.flatMap(\.nodes))
    }

    /// A link given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedLink) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held, tools: [expression.node])
    }

    /// Several links given their places, in the group: their own places left out, said.
    public static func buildExpression(_ expression: [PlacedLink]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held }, tools: expression.map(\.node))
    }

    /// An action given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedButton) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held, tools: [expression.node])
    }

    /// Several actions given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedButton]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held }, tools: expression.map(\.node))
    }

    /// A menu given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedMenu) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held, tools: [expression.node])
    }

    /// Several menus given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedMenu]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held }, tools: expression.map(\.node))
    }

    /// A setting written as a view, in the group: the bar's two-state item for it.
    public static func buildExpression(_ expression: Toggle) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarToggle(projecting: expression).held, tools: expression.nodes)
    }

    /// Settings written as views, several, from something that already produced a list.
    public static func buildExpression(_ expression: [Toggle]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarToggle(projecting: $0).held }, tools: expression.flatMap(\.nodes))
    }

    /// A setting given its place, in the group, which stands where the group does: its own place left out, said.
    public static func buildExpression(_ expression: PlacedToggle) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.item.held, tools: [expression.node])
    }

    /// Several settings given their places, from something that already produced a list.
    public static func buildExpression(_ expression: [PlacedToggle]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { $0.item.held }, tools: expression.map(\.node))
    }

    /// Words in the group: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Text) -> ToolbarGroupContent {
        ToolbarGroupContent(items: ToolbarLabel(expression).held, tools: expression.nodes)
    }

    /// Words, several, from something that already produced a list.
    public static func buildExpression(_ expression: [Text]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap { ToolbarLabel($0).held }, tools: expression.flatMap(\.nodes))
    }

    /// Words with their picture in the group: the bar's own, nobody chooses them.
    public static func buildExpression(_ expression: Label) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.barLabel.held, tools: expression.nodes)
    }

    /// Words with their pictures, several, from something that already produced a list.
    public static func buildExpression(_ expression: [Label]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap(\.barLabel.held), tools: expression.flatMap(\.nodes))
    }

    /// The statements of the closure, in the order they are written.
    public static func buildBlock(_ components: ToolbarGroupContent...) -> ToolbarGroupContent {
        ToolbarGroupContent(items: components.flatMap(\.items), tools: components.flatMap(\.tools))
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
