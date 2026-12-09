// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One value selected out of a list of values.
///
///     enum Span: CaseIterable, Hashable { case day, week, month }
///     @State private var span = Span.week
///
///     Picker(Span.allCases, selection: $span) { "\($0)" }
///         .placeholder("Span")
///
/// The selection is one of the values, not a place in the list: the list
/// may change its order and the selection stays. A selection is always a
/// state, which the picker reads as it is described. Each value shows by its caption -
/// its description unless the picker is given one. The picker takes
/// `.textColor` but has no `.text`: the field shows the selected value's
/// caption, or the placeholder while nothing is selected. Written in a menu,
/// its options stand there as a group of their own, the selected one checked.
public struct Picker: ElementView, TextColorElement, FontElement, TextAlignmentElement, TintElement,
    FocusElement, PopupElement, PlaceholderElement {
    /// The node this control describes.
    public var node: Node

    /// The version its values raise as they move, which its group in a menu hands the hosts.
    var optionsValues: RaisedNumber?

    /// The selected value's place in the list, read as the picker is described; -1 for none.
    var selectedPlace: @MainActor () -> Int = { -1 }

    /// A picker offering `items`, each by its `caption`, with the one
    /// `selection` holds selected; the value the user selects is written into
    /// it.
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, shown and written back into.
    ///   - caption: the words each value shows by; its description unless given.
    public init<Item: Equatable>(
        _ items: [Item], selection: Binding<Item>, caption: (Item) -> String = { "\($0)" }
    ) {
        let write: @MainActor (Item?) -> Void = { if let value = $0 { selection.wrappedValue = value } }
        self.init(items, read: { selection.wrappedValue }, write: write, caption: caption)
    }

    /// A picker offering `items`, each by its `caption`, with nothing selected
    /// while `selection` holds nil - the placeholder shows then - and the value
    /// the user selects written into it.
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, or nil, shown and written back into.
    ///   - caption: the words each value shows by; its description unless given.
    public init<Item: Equatable>(
        _ items: [Item], selection: Binding<Item?>, caption: (Item) -> String = { "\($0)" }
    ) {
        let write: @MainActor (Item?) -> Void = { if let value = $0 { selection.wrappedValue = value } }
        self.init(items, read: { selection.wrappedValue }, write: write, caption: caption)
    }

    /// The selection crosses as the selected value's place in the list, worked
    /// out again at each build, and a selection reported comes back as its value.
    /// Design: docs/design/views/bindings.md#two-way-controls
    private init<Item: Equatable>(
        _ items: [Item], read: @escaping @MainActor () -> Item?, write: @escaping @MainActor (Item?) -> Void,
        caption: (Item) -> String
    ) {
        node = Node(contract: PickerContract.self)
        node.write(ChoiceElementContract.options, items.map(caption))
        optionsValues = RaisedNumber(MenuPickerContract.optionsVersion.token, by: items)
        selectedPlace = { read().flatMap { items.firstIndex(of: $0) } ?? -1 }
        self = described(
            .selectedIndex,
            read: { read().flatMap { items.firstIndex(of: $0) } ?? -1 },
            write: { place in if items.indices.contains(place) { write(items[place]) } },
            on: .selectedIndexChanged)
        // A choice selecting nothing new - the value it holds, at its place or another, or a place no value stands at -
        // writes nothing and wakes no handler: the event says another value was selected.
        node.addAdmission(.selectedIndexChanged) { payload in
            guard let place = payload?.first?.int else { return true }
            return items.indices.contains(place) && read() != items[place]
        }
    }

    // MARK: Events

    /// The user has selected another value, after the selection's write: the
    /// handler reads it there. A selection the application makes raises nothing.
    public func onSelectionChanged(_ handler: @escaping @MainActor () throws -> Void) -> Modified {
        onEvent(ChoiceElementContract.selectedIndexChanged) { (_: Int) in try handler() }
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onSelectionChanged(policy: GatePolicy, _ handler: @escaping EventHandler) -> Modified {
        onEvent(ChoiceElementContract.selectedIndexChanged, policy: policy) { (_: Int) in try await handler() }
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onSelectionChanged(gate: Gate, _ handler: @escaping EventHandler) -> Modified {
        onEvent(ChoiceElementContract.selectedIndexChanged, gate: gate) { (_: Int) in try await handler() }
    }
}

extension Picker {
    /// How the values are offered: `.menu`, the default - a field opening the
    /// list - `.segmented`, a row of segments, or `.radio`, a radio button
    /// for each. A list opens only from a menu. Said where the picker is
    /// written: a style is chosen by it, `Style<Picker>(kind:)`, and
    /// gives none.
    ///
    ///     Picker(Span.allCases, selection: $span) { "\($0)" }
    ///         .kind(.segmented)
    public func kind(_ value: PickerKind) -> Modified {
        setValue(PickerContract.kind, value)
    }
}
