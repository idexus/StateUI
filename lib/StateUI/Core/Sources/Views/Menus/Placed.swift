// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension ToolbarItem {
    /// Where the item stands on its bar, each part only where said: the pane of its sidebar view it stands over - by
    /// default its declarer's - the edge of the bar or its overflow, and its order among the others there, lower
    /// earlier. In a `ToolbarGroup` an item stands where its group does.
    ///
    ///     .toolbar {
    ///         Button("Add folder") { add() }.placement(.sidebar, at: .start, order: 1)
    ///         Text("\(unread) unread").placement(at: .start)
    ///     }
    ///
    /// - Parameters:
    ///   - pane: over the sidebar or over the detail; off any sidebar view it changes nothing.
    ///   - position: at the bar's start, its end - unsaid - or behind its overflow menu, where a menu is a submenu
    ///     under its words and words are an entry nobody can choose.
    ///   - order: where it stands among the others at its position.
    /// - Returns: the item given its place, which takes what the item takes, in any order.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> Placed<Self> {
        Placed(self).placement(pane, at: position, order: order)
    }

    /// Whether the item hides with its sidebar view's sidebar rather than move to the start of the detail's part of
    /// the bar while the sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> Placed<Self> {
        Placed(self).hidesWithSidebar(value)
    }
}

/// An item given its place on a bar - what `.placement` and `.hidesWithSidebar` make of it. It takes what the item
/// takes, in any order: each modifier is written on the item, which the bar makes its own of once, its place beside
/// it. What a view alone takes - a gesture, a handle, a page's furniture - is the item's before its place, and keeps
/// it off a bar.
///
///     .toolbar {
///         Button("Clear") { saved = 0 }
///             .placement(at: .overflow)
///             .isEnabled(saved > 0)
///             .role(.destructive)
///     }
/// Design: docs/design/views/builders.md#a-button-on-a-bar
public struct Placed<Item: ToolbarItem>: ToolbarItem {
    /// The item, as written.
    var item: Item

    /// Where it stands: its group of one, its placement written on it.
    private var place = Node(contract: ToolbarGroupContract.self)

    /// `item`, placed.
    init(_ item: Item) {
        self.item = item
    }

    /// The item's node, which every modifier writes on as it would before its place; an item writing none keeps its own.
    public var node: Node {
        get { item.node }
        set {
            guard var written = item as? any PropertyContainer else { return }
            written.node = newValue
            if let written = written as? Item { item = written }
        }
    }

    /// Where it stands, each part only where said: the pane of its sidebar view, the edge of the bar or its overflow,
    /// and its order among the others there, lower earlier.
    public func placement(
        _ pane: SidebarViewPane? = nil, at position: ToolbarPosition? = nil, order: Int? = nil
    ) -> Placed {
        var copy = self
        copy.place.place(pane, at: position, order: order)
        return copy
    }

    /// Whether it hides with its sidebar view's sidebar rather than move to the start of the detail's part while the
    /// sidebar is not shown.
    public func hidesWithSidebar(_ value: Bool) -> Placed {
        var copy = self
        copy.place.write(ToolbarGroupContract.hidesWithSidebar, value)
        return copy
    }

    /// Itself, the item written as `item` says.
    private func with(_ item: Item) -> Placed {
        var copy = self
        copy.item = item
        return copy
    }
}

extension Placed: BarWritten {
    /// The bar's own item, standing where it says.
    var barItem: BarItem {
        var made = item.onBar
        made.alone.properties.merge(place.properties) { _, said in said }
        return made
    }
}

// What the item wears it wears placed: a tier a line.

extension Placed: PropertyContainer where Item: PropertyContainer {
    /// A copy with one thing changed on the item: what every modifier is built from.
    public func modified(_ change: (inout Node) -> Void) -> Placed {
        // The item's own road, which knows what it keeps beside its node; one answering another type is written on its node.
        if let written = item.modified(change) as? Item { return with(written) }
        var copy = self
        change(&copy.node)
        return copy
    }
}
extension Placed: ModifiableElement where Item: ModifiableElement {}
extension Placed: VisualElement where Item: VisualElement {}
extension Placed: VisualElementProperties where Item: VisualElementProperties {}
extension Placed: ActionElement where Item: ActionElement {}
extension Placed: AutomationElement where Item: AutomationElement {}
extension Placed: BarButtonElement where Item: BarButtonElement {}
extension Placed: BarItemElement where Item: BarItemElement {}
extension Placed: BorderElement where Item: BorderElement {}
extension Placed: ButtonMenuElement where Item: ButtonMenuElement {}
extension Placed: ButtonProperties where Item: ButtonProperties {}
extension Placed: ClickElement where Item: ClickElement {}
extension Placed: ContentModeElement where Item: ContentModeElement {}
extension Placed: FontElement where Item: FontElement {}
extension Placed: IconPlacementElement where Item: IconPlacementElement {}
extension Placed: ItemElement where Item: ItemElement {}
extension Placed: LetterSpacingElement where Item: LetterSpacingElement {}
extension Placed: LineBreakElement where Item: LineBreakElement {}
extension Placed: LineHeightElement where Item: LineHeightElement {}
extension Placed: PaddingElement where Item: PaddingElement {}
extension Placed: PlaceholderElement where Item: PlaceholderElement {}
extension Placed: PressElement where Item: PressElement {}
extension Placed: ShortcutElement where Item: ShortcutElement {}
extension Placed: TextAlignmentElement where Item: TextAlignmentElement {}
extension Placed: TextAndIconElement where Item: TextAndIconElement {}
extension Placed: TextColorElement where Item: TextColorElement {}
extension Placed: TextDecorationsElement where Item: TextDecorationsElement {}
extension Placed: TextProperties where Item: TextProperties {}
extension Placed: TextualElement where Item: TextualElement {}
extension Placed: TintElement where Item: TintElement {}
extension Placed: ToggleElement where Item: ToggleElement {}

extension Placed where Item: View, Item.Modified == Item {
    /// Who this item is among the others, as `View.id(_:)`.
    public func id(_ value: some Hashable) -> Placed { with(item.id(value)) }
}

extension Placed where Item: View & ButtonProperties, Item.Modified == Item {
    /// The menu a held press or the other mouse button opens, as `View.contextMenu(_:)`: on a bar, the menu its held
    /// press opens. A placed `Menu` has none: it holds one set of entries.
    public func contextMenu(@MenuBuilder _ items: () -> MenuEntries) -> Placed { with(item.contextMenu(items)) }
}

extension Placed where Item: StyleTarget, Item.Modified == Item {
    /// The keyed style it wears, as the item's own `.style(_:)`: on a bar the one its key names, else the look of the
    /// bar's items of its kind (`.toolbarButton`, `.toolbarToggle`, `.toolbarText`, `.toolbarLabel`); nil for theirs.
    public func style(_ key: StyleKey<Item>?) -> Placed { with(item.style(key)) }

    /// What changes while it is in a state, as the item's own `.controlState(_:_:)`.
    public func controlState(
        _ state: ControlState<Item>,
        _ setters: (Styling<Item, StyleScope.InControlState>) -> Styling<Item, StyleScope.InControlState>
    ) -> Placed {
        with(item.controlState(state, setters))
    }

    /// A state it is heard entering, as the item's own `.controlState(_:)`.
    public func controlState(_ state: ControlState<Item>) -> Placed { with(item.controlState(state)) }

    /// Runs as it enters one of `states`, as the item's own `.onControlStateChanged(_:_:)`.
    public func onControlStateChanged(
        _ states: [ControlState<Item>] = [], _ handler: @escaping @MainActor (ControlState<Item>) throws -> Void
    ) -> Placed {
        with(item.onControlStateChanged(states, handler))
    }

    /// The same, with a handler that awaits: its `policy` says what entering a state does while a run is under way.
    public func onControlStateChanged(
        _ states: [ControlState<Item>] = [], policy: GatePolicy,
        _ handler: @escaping ValueEventHandler<ControlState<Item>>
    ) -> Placed {
        with(item.onControlStateChanged(states, policy: policy, handler))
    }
}

extension Placed where Item == Button {
    /// What it stands for in its window, as `Button.role(_:)`: a destructive one is drawn so on a bar.
    public func role(_ role: ButtonRole) -> Placed { with(item.role(role)) }
}

extension Placed where Item == Menu {
    /// Who this menu is among the others, as `Menu.id(_:)`: a menu joining the platform's takes none, which is said.
    public func id(_ value: some Hashable) -> Placed { with(item.id(value)) }

    /// The platform's menu it joins on the menu bar, as `Menu.joins(_:)`.
    public func joins(_ menu: StandardMenu) -> Placed { with(item.joins(menu)) }

    /// Whether the button opening it shows the arrow saying its click opens a menu, as `Menu.showsMenuArrow(_:)`.
    public func showsMenuArrow(_ value: Bool) -> Placed { with(item.showsMenuArrow(value)) }

    /// Its picture, as `Menu.icon(_:)`.
    public func icon(_ value: ImageSource) -> Placed { with(item.icon(value)) }

    /// The keyed style it wears, as `Menu.style(_:)`: on a bar the one its key names, else the look of the bar's actions
    /// (`.toolbarButton`); nil for theirs.
    public func style(_ key: StyleKey<Button>?) -> Placed { with(item.style(key)) }
}

extension Placed where Item == Picker {
    /// How its values are offered, as `Picker.kind(_:)`: on a bar its button's menu, and leaves another out by name.
    public func kind(_ value: PickerKind) -> Placed { with(item.kind(value)) }

    /// The user has selected another value, as `Picker.onSelectionChanged(_:)`.
    public func onSelectionChanged(_ handler: @escaping @MainActor () throws -> Void) -> Placed {
        with(item.onSelectionChanged(handler))
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes again while a run is
    /// under way.
    public func onSelectionChanged(policy: GatePolicy, _ handler: @escaping EventHandler) -> Placed {
        with(item.onSelectionChanged(policy: policy, handler))
    }
}

extension Placed where Item == Toggle {
    /// The menu a held press or the other mouse button opens, as `View.contextMenu(_:)`: a bar's setting takes none,
    /// and leaves it out by name.
    public func contextMenu(@MenuBuilder _ items: () -> MenuEntries) -> Placed { with(item.contextMenu(items)) }

    /// Its form, as `Toggle.kind(_:)`: a bar's item takes none, and leaves it out by name.
    public func kind(_ value: ToggleKind) -> Placed { with(item.kind(value)) }

    /// Its picture both ways, as `Toggle.icon(_:)`.
    public func icon(_ value: ImageSource) -> Placed { with(item.icon(value)) }
}
