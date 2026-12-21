// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An arrangement is a view that stands where a page stands, told by the type of the view written there.
// Design: docs/design/views/pages.md#an-arrangement-is-a-view

/// A view arranging pages: `NavigationStack`, `TabView`, `SidebarView` - the library's own, told by their type.
protocol BuiltInArrangement: Arrangement {}

extension NodeType {
    /// The arrangements' node types.
    static let arrangements: Set<NodeType> = [
        NavigationStackContract.nodeType, TabViewContract.nodeType, SidebarViewContract.nodeType,
    ]

    /// Where a page stands: in a window, among an arrangement's pages, and in a sheet.
    static let pagePositions: Set<NodeType> = arrangements.union([WindowContract.nodeType, SheetContract.nodeType])
}

extension Node {
    /// Whether a view of this type builds an arrangement at its root; nil where its body chooses at run time, or
    /// holds a view of any type.
    static func isArrangement<Shown: View>(_ shown: Shown.Type) -> Bool? {
        if shown is any BuiltInArrangement.Type { return true }
        if let holding = shown as? any Holding.Type { return holding.isArrangement }
        if Shown.Body.self is Never.Type { return false }

        return isArrangement(Shown.Body.self)
    }

    /// Whether this node builds an arrangement: told by its type, or by the type of the view it is a placeholder
    /// for, or by what it holds as an anchor; nil where that type cannot tell.
    var isArrangement: Bool? {
        if type == .anchor { return children.first?.isArrangement }
        guard let composed else { return NodeType.arrangements.contains(type) }

        return composed.shown.flatMap { Node.isArrangement($0) }
    }
}

/// A view holding others, telling by its type whether it builds an arrangement.
@MainActor
private protocol Holding {
    static var isArrangement: Bool? { get }
}

/// An `if`/`else` builds one where both of its branches do.
extension Either: Holding where First: View, Second: View {
    static var isArrangement: Bool? {
        let first = Node.isArrangement(First.self)
        return first == Node.isArrangement(Second.self) ? first : nil
    }
}

/// A modifier keeps what its view builds.
extension ModifiedContent: Holding {
    static var isArrangement: Bool? { Node.isArrangement(Content.self) }
}

/// A view of any type cannot tell.
extension AnyView: Holding {
    static var isArrangement: Bool? { nil }
}

// A content layout cannot become the parent of an arrangement. Keep the page in its original position.
// Design: docs/design/views/pages.md#an-arrangement-is-a-view
extension View {
    func wrappingContent(_ modifier: String, in layout: () -> some View) -> some View {
        if Node.isArrangement(Self.self) ?? (node.isArrangement == true) {
            complain("\(modifier) requires page content and was left out. Apply it inside the arrangement.")
            return ContentLayout<Self>(node: node, flips: Node.flips(of: self))
        }
        return ContentLayout<Self>(node: layout().node, flips: false)
    }

    /// The view with `inset` - a `SafeAreaInset` holding its layer - standing along one of its edges: an
    /// arrangement holds it apart from its pages, after them, as its own; any other view stands inside it, first.
    /// Design: docs/design/views/pages.md#what-an-arrangement-declares
    func standingInset(_ inset: Node) -> some View {
        if Node.isArrangement(Self.self) ?? (node.isArrangement == true) {
            let flips = Node.flips(of: self)
            return ContentLayout<Self>(node: node.writing({ $0.appendDeclared(inset) }, flips: flips), flips: flips)
        }
        var holder = inset
        holder.children.insert(node, at: 0)
        holder.wrapsPageContent = true
        return ContentLayout<Self>(node: holder, flips: false)
    }
}

private struct ContentLayout<Content: View>: ElementView, Holding, Flipping {
    var node: Node
    let flips: Bool

    static var isArrangement: Bool? { Node.isArrangement(Content.self) }
    static var flips: Bool { isArrangement != false && Node.flips(Content.self) }

    func modified(_ change: (inout Node) -> Void) -> Self {
        Self(node: node.writing(change, flips: flips), flips: flips)
    }
}
