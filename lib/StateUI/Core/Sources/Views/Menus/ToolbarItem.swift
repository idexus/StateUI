// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An element a bar holds as its own: a `ToolbarButton` - an action, a menu or both - a `ToolbarToggle`, a setting,
/// or a `ToolbarLabel`, words nobody chooses, standing alone or in a `ToolbarGroup`. An application writes a
/// `Button`, a `Link`, a `Menu`, a `Toggle` or a `Text` there, which the bar's builder makes its own.
///
///     .toolbar {
///         Button("Save") { save() }
///     }
@MainActor
public protocol ToolbarItem: Element {}

/// An item that says where it stands when it stands alone: its group of one, its placement written on it.
@MainActor
protocol PlacedToolbarItem: ToolbarItem {
    /// The group it stands in alone.
    var alone: Node { get }

    /// Whether it stands on no bar: it was written with what a bar cannot honor.
    var refused: Bool { get }
}

extension PlacedToolbarItem {
    var refused: Bool { false }
}

extension ToolbarItem {
    /// The group of its own the item stands in alone; none for an item standing on no bar.
    var standingAlone: [Node] {
        guard !isRefused else { return [] }
        var group = (self as? any PlacedToolbarItem)?.alone ?? Node(contract: ToolbarGroupContract.self)
        group.write(ToolbarGroupContract.standsAlone, true)
        // Who its item is, so an item before it coming and going leaves it the same element - a search the user
        // opened stays open - and apart from any view of that id beside the bar.
        if group.identity == nil, let identity = node.identity { group.identify(StandingAlone(item: identity)) }
        // Shown from a state, the item takes its group with it: the bar's holder reads it.
        var item = node
        group.driven[VisualElementContract.isVisible.token] = item.driven.removeValue(forKey: VisualElementContract.isVisible.token)
        group.children = [item]
        return [group]
    }

    /// The item as a group holds it: its own placement left out, and said once; none for an item standing on no
    /// bar.
    var held: [Node] {
        guard !isRefused else { return [] }
        if let placed = self as? any PlacedToolbarItem, !placed.alone.properties.isEmpty {
            complain("A toolbar item in a ToolbarGroup stands where its group does: its placement was left out")
        }
        return [node]
    }

    /// Whether the item stands on no bar.
    private var isRefused: Bool { (self as? any PlacedToolbarItem)?.refused ?? false }
}

/// Who a group of one item is: its item's identity on its bar, apart from the same identity written on a view or on
/// the view's other bar.
struct StandingAlone: Hashable {
    let item: AuthoredIdentity
    var edge = ToolbarEdge.top
}
