// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An item of a bar: a `Button`, an action; a `Link`, an action opening its address; a `Menu`; a `Picker`, a button
/// saying its selected value; a `Toggle`, a setting; a `Text` or a `Label`, words nobody chooses - standing alone or in
/// a `ToolbarGroup`, or given its place there (`Placed`). An extension's own item is one where its node is a bar's own
/// element - an action's, a setting's, words'. A view of the application's own is none: items written once are a
/// function under `@ToolbarBuilder`.
///
///     .toolbar {
///         Button("Save") { save() }
///         Button("Delete") { delete() }.placement(at: .overflow)
///     }
@MainActor
public protocol ToolbarItem: Element {}

/// An item of the library's own, which its bar makes its own item of.
/// Design: docs/design/views/builders.md#a-button-on-a-bar
@MainActor
protocol BarWritten: ToolbarItem {
    /// What it is on a bar - said once where something written on it was left out or keeps it off.
    var barItem: BarItem { get }
}

extension ToolbarItem {
    /// The item as its bar holds it; an extension's own as it stands where a bar shows its node, else off the bar,
    /// said once.
    var onBar: BarItem {
        if let written = (self as? any BarWritten)?.barItem { return written }
        let own = node
        let stands = NodeType.toolbarItemTypes.contains(own.type)
        if !stands { complain(noBarsElement(Self.self), code: .unsupportedContext) }
        return BarItem(node: own, refused: !stands)
    }
}

/// What is said of an item no bar shows.
private func noBarsElement(_ item: Any.Type) -> String {
    "\(item) on a bar stands nowhere: a bar shows a Button, a Link, a Menu, a Picker, a Toggle, a Text or a Label, or "
        + "an item whose node is a bar's own element. Write items used twice as a function under @ToolbarBuilder"
}

@_spi(Host) extension NodeType {
    /// What stands on a bar among its groups: an action, a setting, words.
    public static let toolbarItemTypes: Set<NodeType> = [.toolbarButton, .toolbarToggle, .toolbarLabel]
}

/// An item as its bar holds it: the bar's own node, and where it stands when it stands alone.
@MainActor
struct BarItem {
    /// The bar's own item.
    var node: Node

    /// The group it stands in alone, its placement written on it.
    var alone: Node

    /// Whether it stands on no bar: it was written with what a bar cannot honor.
    var refused: Bool

    /// The bar's own item `node`, standing alone in `alone`.
    init(node: Node, alone: Node = Node(contract: ToolbarGroupContract.self), refused: Bool = false) {
        (self.node, self.alone, self.refused) = (node, alone, refused)
    }

    /// The bar's own item a bar makes of what an element was written with.
    init(_ made: Projection) {
        self.init(node: made.made, refused: made.refused)
    }

    /// The group of its own the item stands in alone; none for an item standing on no bar.
    var standingAlone: [Node] {
        guard !refused else { return [] }
        var group = alone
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
        guard !refused else { return [] }
        if !alone.properties.isEmpty {
            complain("A toolbar item in a ToolbarGroup stands where its group does: its placement was left out")
        }
        return [node]
    }
}

/// Who a group of one item is: its item's identity on its bar, apart from the same identity written on a view or on
/// the view's other bar.
struct StandingAlone: Hashable {
    let item: AuthoredIdentity
    var edge = ToolbarEdge.top
}

extension Node {
    /// Writes where a group of actions stands, each part only where said.
    mutating func place(_ pane: SidebarViewPane?, at position: ToolbarPosition?, order: Int?) {
        if let pane { write(ToolbarGroupContract.pane, pane) }
        if let position { write(ToolbarGroupContract.position, position) }
        if let order { write(ToolbarGroupContract.order, order) }
    }
}
