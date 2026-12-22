// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Words on its page's bar that nobody chooses, as a `Text` or a `Label` on a bar is - most often on the bar at the
/// page's foot, a desktop's thin status bar or a phone's bottom toolbar. A `Text` or a `Label` given a place on a bar
/// is one.
///
///     struct InboxPage: View {
///         let unread: Int
///
///         var body: some View {
///             VStack { … }
///                 .toolbar(.bottom) {
///                     Text("\(unread) unread").placement(at: .start)
///                 }
///         }
///     }
///
/// It stands where an action would, by the same `.placement`, and behind the
/// overflow it is an entry nobody can choose.
@_spi(Host) public struct ToolbarLabel: ToolbarItem, BarWritten, BarItemElement, BorderElement, TextColorElement, FontElement,
    PaddingElement {
    /// The node this item describes.
    public var node: Node

    /// The group it stands in alone, which its placement is written on.
    var alone = Node(contract: ToolbarGroupContract.self)

    /// Whether it stands on no bar: its words were written with what a bar cannot honor.
    let refused: Bool

    /// The label `text` is on a bar: its words, who it is and the look a bar's words wear.
    public init(_ text: Text) {
        self.init(text, author: Text.nodeType)
    }

    /// The label `label` is on a bar: the same, its picture before its words.
    public init(_ label: Label) {
        self = label.barLabel
    }

    /// The same, `text` written by `author`, which what is said of it names, with the members
    /// `leaving` names written on the view and left out too.
    init(_ text: Text, author: NodeType, leaving unshown: [String] = []) {
        let view = author == Label.nodeType ? "Label" : "Text"
        let words = text.barWords(on: Node(contract: ToolbarLabelContract.self), of: view, leaving: unshown)
        node = words.made
        node.barStanding = BarStanding(author: author)
        refused = words.refused
    }

    /// The picture before its words.
    func picture(_ value: ImageSource) -> Self {
        setValue(IconElementContract.icon, value)
    }

    /// The item as its bar holds it.
    var barItem: BarItem { BarItem(node: node, alone: alone, refused: refused) }

    /// Who this item is among the others of its declaration, so an item
    /// inserted in the middle is matched to itself rather than to whichever
    /// stood there.
    public func id(_ value: some Hashable) -> Modified {
        var copy = self
        copy.node.identify(value)
        return copy
    }

    /// Where the item stands, each part of it only where said: the pane of
    /// its sidebar view it stands over - by default its declarer's - the edge of
    /// the bar or its overflow, and its order among the others there, lower earlier.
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
