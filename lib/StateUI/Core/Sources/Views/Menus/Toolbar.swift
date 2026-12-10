// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A bar standing in content, wherever it is written: the platform's own bar, holding what a page's bar holds -
/// buttons, toggles, menus, links, pickers, words, room, and groups of them - as the bar at a page's foot shows them.
///
///     VStack {
///         TextEditor($text)
///         Toolbar {
///             Button("Bold") { bold() }
///             Button("Italic") { italic() }
///             Spacer()
///             Menu("More") { Button("Clear") { clear() } }
///         }
///     }
///
/// A page says its own actions with `.toolbar { }`, which its platform composes into the page's bar with the
/// arrangements' around it; a `Toolbar` is a view, laid out where it stands, as wide as its room. Its look is a
/// bar's - `.barBackground`, `.barForegroundColor`, `.barButtonStyle`, `.barGroupSpacing` - on it or in a
/// `Style<Toolbar>`; its items wear the styles of a bar at a page's foot. Holding nothing, it takes no room, and
/// a page's search stands on its top bar alone: a `SearchField` written here is left out.
public struct Toolbar: ElementView, BarElement {
    /// The node this view describes.
    public var node: Node

    /// A bar holding `content`'s items and groups, in reading order.
    public init(@ToolbarBuilder _ content: () -> ToolbarContent) {
        node = Node(
            contract: ToolbarContract.self,
            children: content().groups(standingAt: .bottom, searchLeftOut: SearchField.offAToolbar))
    }
}
