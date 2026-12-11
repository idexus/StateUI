// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A `Button` given its place on a bar - what `.placement` and `.hidesWithSidebar` make of it. It takes what the
/// button takes, in any order: each modifier is written on the button, which the bar's builder makes its button of
/// once, its place beside it. What a view alone takes - a gesture, a handle, a page's furniture - is the button's
/// before its place, and keeps it off a bar.
///
///     .toolbar {
///         Button("Clear") { saved = 0 }
///             .placement(at: .overflow)
///             .isEnabled(saved > 0)
///             .role(.destructive)
///     }
public struct PlacedButton: VisualElement, TextualElement, LetterSpacingElement, FontElement, PaddingElement,
    BorderElement, ContentModeElement, ButtonProperties, IconPlacementElement, ButtonMenuElement, TextAndIconElement,
    PressElement, ShortcutElement, LineBreakElement {
    /// The button's node, which every modifier writes on as it would before its place.
    public var node: Node

    /// Where it stands: its group of one, its placement written on it.
    var place = Node(contract: ToolbarGroupContract.self)

    /// `button`, placed.
    init(_ button: Button) {
        node = button.node
    }

    /// The button it stands for, as written.
    var button: Button {
        var button = Button()
        button.node = node
        return button
    }

    /// The bar's button it is: the button made a bar's - said once where something written on it was left out or
    /// keeps it off - its look there and its place.
    @MainActor
    var item: ToolbarButton {
        var item = ToolbarButton(projecting: button)
        item.alone.properties.merge(place.properties) { _, said in said }
        return item
    }

    /// What it stands for in its window, as `Button.role(_:)`: a destructive one is drawn so on a bar.
    public func role(_ role: ButtonRole) -> PlacedButton {
        with(button.role(role))
    }

    /// The form it takes on a page, as `Button.kind(_:)`: a bar's action stands in the bar's own form.
    public func kind(_ kind: ButtonKind) -> PlacedButton {
        with(button.kind(kind))
    }

    /// The keyed style it wears, as `Button.style(_:)`: on a bar the one its key names, else the look of the bar's actions
    /// (`.toolbarButton`); nil for theirs.
    public func style(_ key: StyleKey<Button>?) -> PlacedButton {
        with(button.style(key))
    }

    /// What changes while it is in a state, as `Button.controlState(_:_:)`.
    public func controlState(
        _ state: ControlState<Button>,
        _ setters: (Styling<Button, StyleScope.InControlState>) -> Styling<Button, StyleScope.InControlState>
    ) -> PlacedButton {
        with(button.controlState(state, setters))
    }

    /// A state it is heard entering, as `Button.controlState(_:)`.
    public func controlState(_ state: ControlState<Button>) -> PlacedButton {
        with(button.controlState(state))
    }

    /// The menu a held press or the other mouse button opens, as `View.contextMenu(_:)`: on a bar, the menu its
    /// held press opens.
    public func contextMenu(@MenuBuilder _ items: () -> MenuEntries) -> PlacedButton {
        with(button.contextMenu(items))
    }

    /// Where it stands, each part only where said: the pane of its sidebar view, the edge of the bar or its overflow,
    /// and its order among the others there, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> PlacedButton {
        var copy = self
        copy.place.place(pane, at: position, order: order)
        return copy
    }

    /// Whether it hides with its sidebar view's sidebar rather than move to the start of the detail's part while the
    /// sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> PlacedButton {
        var copy = self
        copy.place.write(ToolbarGroupContract.hidesWithSidebar, value)
        return copy
    }

    /// Itself, the button written as `button` says.
    private func with(_ button: Button) -> PlacedButton {
        var copy = self
        copy.node = button.node
        return copy
    }
}
