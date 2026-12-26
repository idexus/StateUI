// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A menu: a caption and the entries it opens - on the menu bar, or one level
/// down inside another menu.
///
///     .menuBar {
///         Menu("File") {
///             Button("New") { create() }
///             Menu("Recent") {
///                 recent.map { file in
///                     Button(file) { open(file) }
///                 }
///             }
///             Separator()
///             Button("Close") { close() }
///         }
///         .joins(.file)
///     }
///
/// In a page's content and on its bar a menu is the button opening it - the platform's own, its click opening the
/// menu, an arrow saying so; on the menu bar, in a view's `.contextMenu` or inside another menu, it is the menu one
/// level down. A button with an action of its own and a menu beside it is a `Button` given a `.menu`.
/// Put additional actions inside the menu, directly or in a submenu. A separate context menu is unsupported.
/// A menu's face is its words, or a `Label` saying its picture with them: it holds no content of its own.
///
///     Menu("Sort") {
///         Button("By name") { sort(.name) }
///         Button("By date") { sort(.date) }
///     }
public struct Menu: ElementView, TextualElement, LetterSpacingElement, FontElement, PaddingElement, BorderElement,
    TextAndIconElement, FocusElement, PressElement, LineBreakElement {
    /// The node this menu describes: the button opening it, holding the menu.
    public var node: Node

    /// A menu captioned `text`, holding whatever the closure lists.
    ///
    /// Its entries are a `Button`, a `Link`, a `Toggle`, a `Picker`, a `Text` heading a section, another `Menu` and a
    /// `Separator`, with an `if` or an array of them among them.
    ///
    /// - Parameter text: the caption - "File", "Edit", "View" on the bar, or the
    ///   row that opens it inside another menu.
    /// - Parameter items: the entries, in the order they are written.
    public init(_ text: String, @MenuBuilder items: () -> MenuEntries) {
        node = Self.opening(Button(text), items)
    }

    /// A menu captioned from a state, `$x`, holding whatever the closure lists: its words read as it is shown.
    public init(_ text: Binding<String>, @MenuBuilder items: () -> MenuEntries) {
        node = Self.opening(Button(text), items)
    }

    /// A menu saying what `label` does, holding whatever the closure before it lists. In content the button opening it takes
    /// the label's words and picture, its size, side and room; a bar's item and a submenu's entry place the picture their
    /// own way, where they show one. A menu on the menu bar shows its words alone, the picture left out, said.
    ///
    ///     Menu {
    ///         Button("Rename") { rename() }
    ///         Button("Duplicate") { duplicate() }
    ///     } label: {
    ///         Label("More", icon: .more)
    ///     }
    ///     .shows(.iconOnly)
    public init(@MenuBuilder items: () -> MenuEntries, label: () -> Label) {
        node = Self.opening(label().describing(Button(), called: "Menu"), items)
    }

    /// The menu `node` describes - a menu given its place on a bar, as written.
    init(made node: Node) {
        self.node = node
    }

    /// The button opening `items` by its click - what a menu in content and on a bar is.
    private static func opening(_ button: Button, _ items: () -> MenuEntries) -> Node {
        button.menu(items).setValue(ButtonMenuElementContract.menuOpening, .click).node
    }

    /// Who this menu is among the others, so it stays matched to itself when
    /// the menus around it come and go; without one it is matched by position.
    /// On the menu bar a menu joins the one of an equal id declared around it.
    public func id(_ value: some Hashable) -> Self {
        var copy = self
        if let joined = node.identity?.value.base as? PlatformMenu {
            complain("A menu joining the platform's \(joined.menu) is who it is by that: `.id` cannot stand beside "
                + "`.joins`, and the join stands.")
            return copy
        }
        copy.node.identify(value)
        return copy
    }

    /// Joins the platform's own menu of that kind on the menu bar - its own
    /// entries stay, and this menu's stand after them as a section of their
    /// own - by this, never by its caption. It is who the menu is, so a menu
    /// joining takes no `.id`.
    ///
    ///     Menu("Plik") { … }.joins(.file)
    public func joins(_ menu: StandardMenu) -> Self {
        var copy = self
        copy.node.identify(PlatformMenu(menu: menu))
        return copy
    }

    /// Whether the button opening the menu in content or on a bar shows the arrow saying its click opens a menu.
    public func showsMenuArrow(_ value: Bool) -> Self {
        setValue(ButtonMenuElementContract.showsMenuArrow, value)
    }

    /// The keyed style it wears: a menu on a page is the button opening it, so it wears a button's style, by a key of
    /// `Button`; nil wears the style every button wears.
    ///
    ///     Menu("…") { … }.style(StyleKey<Button>("actions"))
    public func style(_ key: StyleKey<Button>?) -> Self {
        guard let key else { return modified { $0.properties[StyledElementContract.style.token] = nil } }
        return setValue(StyledElementContract.style, Name(key.name))
    }
}

/// The identity of a menu joining the platform's: no value an application writes is one.
/// Design: docs/design/core/identity-and-diffing.md#menu-identities
struct PlatformMenu: Hashable, Sendable {
    let menu: StandardMenu
}
