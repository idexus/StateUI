// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// An action on its page's bar - or, declared on a sidebar view, on the part of its bar it names - a menu it opens,
/// or both.
///
///     struct NotesPage: View {
///         var body: some View {
///             VStack { … }
///                 .toolbar {
///                     ToolbarButton("Save")
///                         .onClicked { save() }
///
///                     ToolbarButton("Sort")
///                         .icon("sort.png")
///                         .menu {
///                             Button("By name").onClicked { sort(.name) }
///                             Button("By date").onClicked { sort(.date) }
///                         }
///
///                     ToolbarButton("Delete")
///                         .role(.destructive)
///                         .placement(at: .overflow)
///                         .onClicked { delete() }
///                 }
///                 .pageTitle("Notes")
///         }
///     }
///
/// A toolbar button is page furniture rather than a layout view. Its words are
/// always its name - to assistive technology, in its tip and in the overflow -
/// and an item given an `icon` shows the picture alone unless `showsText`
/// says otherwise. Its `.menu` opens as a button's does: by its click where
/// it has no `.onClicked`, else from an arrow of its own or held. Standing
/// alone it says where it stands with `.placement`; in a `ToolbarGroup` it
/// stands where its group does.
public struct ToolbarButton: PlacedToolbarItem, ItemElement, ActionElement, ButtonMenuElement, TextAndIconElement,
    BarButtonElement, BorderElement, TextColorElement, FontElement, PaddingElement {
    /// The node this item describes.
    public var node: Node

    /// The group it stands in alone, which its placement is written on.
    var alone = Node(contract: ToolbarGroupContract.self)

    /// Whether it stands on no bar: the button it was made of was written with what a bar cannot honor.
    var refused = false

    /// An item captioned `text`. Give it an `.onClicked`: an item that does
    /// nothing is one that looks broken.
    public init(_ text: String) {
        node = Node(contract: ToolbarButtonContract.self)
        node.write(TextElementContract.text, text)
    }

    /// A toolbar button with no caption or action supplied.
    public init() {
        node = Node(contract: ToolbarButtonContract.self)
    }

    /// Who this item is among the others of its declaration, so an item
    /// inserted in the middle is matched to itself rather than to whichever
    /// stood there.
    ///
    /// - Parameter value: distinct among the declaration's items, and the same
    ///   value across renders.
    public func id(_ value: some Hashable) -> Modified {
        var copy = self
        copy.node.identify(value)
        return copy
    }

    /// Where the item stands, each part of it only where said: the pane of
    /// its sidebar view it stands over - by default its declarer's - the edge of
    /// the bar or its overflow, and its order among the others there, lower earlier.
    ///
    ///     ToolbarButton("Add folder").placement(.sidebar, at: .start, order: 1)
    ///
    /// - Parameters:
    ///   - pane: over the sidebar or over the detail; off any sidebar view it
    ///     changes nothing.
    ///   - position: at the bar's start, its end - unsaid - or behind its
    ///     overflow menu.
    ///   - order: where it stands among the others at its position.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> Modified {
        var copy = self
        copy.alone.place(pane, at: position, order: order)
        return copy
    }

    /// Whether it hides with its sidebar view's sidebar rather than move to the
    /// start of the detail's part while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> Modified {
        var copy = self
        copy.alone.write(ToolbarGroupContract.hidesWithSidebar, value)
        return copy
    }

}

extension Node {
    /// Writes where a group of actions stands, each part only where said.
    mutating func place(_ pane: SidebarViewPane?, at position: ToolbarPosition?, order: Int?) {
        if let pane { write(ToolbarGroupContract.pane, pane) }
        if let position { write(ToolbarGroupContract.position, position) }
        if let order { write(ToolbarGroupContract.order, order) }
    }
}
