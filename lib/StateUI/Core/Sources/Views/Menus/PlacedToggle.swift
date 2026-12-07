// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A `Toggle` given its place on a bar - what `.placement` and `.hidesWithSidebar` make of it. It takes what the
/// toggle takes, in any order: each modifier is written on the toggle, which the bar's builder makes its item of
/// once, its place beside it. What a view alone takes - a gesture, a handle, a page's furniture - is the toggle's
/// before its place, and keeps it off a bar.
///
///     .toolbar {
///         Toggle("Ruler", isOn: $showsRuler)
///             .placement(at: .start)
///             .icon(on: "ruler_on.png", off: "ruler.png")
///     }
public struct PlacedToggle: VisualElement, TextualElement, TintElement, TextAndIconElement, ShortcutElement,
    ToggleElement {
    /// The toggle's node, which every modifier writes on as it would before its place.
    public var node: Node

    /// The state its value is carried from, as the toggle carried it.
    var isOnSource: Binding<Bool>?

    /// Where it stands: its group of one, its placement written on it.
    var place = Node(contract: ToolbarGroupContract.self)

    /// The look a bar's item wears, by its key, where one was said.
    var barStyle: StyleKey<ToolbarToggle>??

    /// `toggle`, placed.
    init(_ toggle: Toggle) {
        node = toggle.node
        isOnSource = toggle.isOnSource
    }

    /// The toggle it stands for, as written.
    var toggle: Toggle {
        var toggle = Toggle()
        toggle.node = node
        toggle.isOnSource = isOnSource
        return toggle
    }

    /// The bar's two-state item it is: the toggle made a bar's - said once where something written on it was left
    /// out or keeps it off - its look there and its place.
    @MainActor
    var item: ToolbarToggle {
        var item = ToolbarToggle(projecting: toggle)
        if let barStyle { item = item.style(barStyle) }
        item.alone.properties.merge(place.properties) { _, said in said }
        return item
    }

    /// Its form, as `Toggle.kind(_:)`: a bar's item takes none, and leaves it out by name.
    public func kind(_ value: ToggleKind) -> PlacedToggle {
        with(toggle.kind(value))
    }

    /// Its picture both ways, as `Toggle.icon(_:)`.
    public func icon(_ value: ImageSource) -> PlacedToggle {
        with(toggle.icon(value))
    }

    /// The look a bar's item wears, by its key; nil for the bar's own. Placed, its style is the bar's: a page's
    /// toggles' key is said before its place, and a bar leaves it out.
    public func style(_ key: StyleKey<ToolbarToggle>?) -> PlacedToggle {
        var copy = self
        copy.barStyle = .some(key)
        return copy
    }

    /// What changes while it is in a state, as `Toggle.controlState(_:_:)`.
    public func controlState(
        _ state: ControlState<Toggle>,
        _ setters: (Styling<Toggle, StyleScope.InControlState>) -> Styling<Toggle, StyleScope.InControlState>
    ) -> PlacedToggle {
        with(toggle.controlState(state, setters))
    }

    /// A state it is heard entering, as `Toggle.controlState(_:)`.
    public func controlState(_ state: ControlState<Toggle>) -> PlacedToggle {
        with(toggle.controlState(state))
    }

    /// The menu a held press or the other mouse button opens, as `View.contextMenu(_:)`.
    public func contextMenu(@MenuBuilder _ items: () -> MenuEntries) -> PlacedToggle {
        with(toggle.contextMenu(items))
    }

    /// Where it stands, each part only where said: the pane of its sidebar view, the edge of the bar or its overflow,
    /// and its order among the others there, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> PlacedToggle {
        var copy = self
        copy.place.place(pane, at: position, order: order)
        return copy
    }

    /// Whether it hides with its sidebar view's sidebar rather than move to the start of the detail's part while the
    /// sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> PlacedToggle {
        var copy = self
        copy.place.write(ToolbarGroupContract.hidesWithSidebar, value)
        return copy
    }

    /// Itself, the toggle written as `toggle` says.
    private func with(_ toggle: Toggle) -> PlacedToggle {
        var copy = self
        copy.node = toggle.node
        copy.isOnSource = toggle.isOnSource
        return copy
    }
}
