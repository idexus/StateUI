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

    /// An item standing alone, what a bar cannot honor keeping it off, said by name.
    public static func buildExpression(_ expression: some ToolbarItem) -> ToolbarContent {
        ToolbarContent(groups: expression.onBar.standingAlone)
    }

    /// Items, each standing alone.
    public static func buildExpression(_ expression: [some ToolbarItem]) -> ToolbarContent {
        ToolbarContent(groups: expression.flatMap { $0.onBar.standingAlone })
    }

    /// A search field: on a page's bar the bar's search, standing where its platform stands one, its text the state's
    /// as in content.
    public static func buildExpression(_ expression: SearchField) -> ToolbarContent {
        ToolbarContent(groups: BarItem(expression.barProjection()).standingAlone)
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

    /// An item in the group, standing where the group does: a place of its own is left out, said once.
    public static func buildExpression(_ expression: some ToolbarItem) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.onBar.held)
    }

    /// Several, from something that already produced a list.
    public static func buildExpression(_ expression: [some ToolbarItem]) -> ToolbarGroupContent {
        ToolbarGroupContent(items: expression.flatMap(\.onBar.held))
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
