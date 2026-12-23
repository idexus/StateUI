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
/// its description unless the picker is given one - or by a `Label`, its picture
/// beside its words wherever the picker's `.kind` can show one, a value with no
/// picture by a `Text`:
///
///     Picker(Section.allCases, selection: $section) { Label($0.title, icon: $0.icon) }
///         .kind(.tabBar)
///
/// The picker takes
/// `.textColor` but has no `.text`: the field shows the selected value's
/// caption, or the placeholder while nothing is selected. Written in a menu,
/// its options stand there as a group of their own, the selected one checked.
public struct Picker: ElementView, TextColorElement, FontElement, TextAlignmentElement, TintElement,
    FocusElement, PopupElement, PlaceholderElement, TextAndIconElement {
    /// The node this control describes.
    public var node: Node

    /// The version its values raise as they move, which its group in a menu hands the hosts.
    var optionsValues: RaisedNumber?

    /// The selected value's place in the list, read as the picker is described; -1 for none.
    var selectedPlace: @MainActor () -> Int = { -1 }

    /// The words each value shows by, as they stand now, and its picture where the values have one.
    var captions: @MainActor () -> [String] = { [] }
    var icons: [ImageSource?] = []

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
        self.init(items, read: { selection.wrappedValue }, write: write, captions: items.map(caption).map { words in { words } })
    }

    /// A picker offering `items`, each by its `label` - its words with its
    /// picture beside them, or the one `.shows(_:)` asks for - with the one
    /// `selection` holds selected; the value the user selects is written into
    /// it. A value with no picture says a `Text`, among labels too. The picker
    /// shows either its own way: the words and the picture are all it takes.
    ///
    ///     Picker(Section.allCases, selection: $section) { section in
    ///         switch section {
    ///         case .home: Label("Home", icon: .home)
    ///         case .search: Label("Search", icon: .search)
    ///         }
    ///     }
    ///     .kind(.segmented)
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, shown and written back into.
    ///   - label: the words and the picture each value shows by.
    public init<Item: Equatable>(_ items: [Item], selection: Binding<Item>, @PickerLabelBuilder label: (Item) -> Label) {
        let write: @MainActor (Item?) -> Void = { if let value = $0 { selection.wrappedValue = value } }
        self.init(items, read: { selection.wrappedValue }, write: write, labels: items.map(label))
    }

    /// The same, with nothing selected while `selection` holds nil - the
    /// placeholder shows then - and the value the user selects written into it.
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, or nil, shown and written back into.
    ///   - label: the words and the picture each value shows by.
    public init<Item: Equatable>(_ items: [Item], selection: Binding<Item?>, @PickerLabelBuilder label: (Item) -> Label) {
        let write: @MainActor (Item?) -> Void = { if let value = $0 { selection.wrappedValue = value } }
        self.init(items, read: { selection.wrappedValue }, write: write, labels: items.map(label))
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
        self.init(items, read: { selection.wrappedValue }, write: write, captions: items.map(caption).map { words in { words } })
    }

    /// Each value by its label's words and picture.
    private init<Item: Equatable>(
        _ items: [Item], read: @escaping @MainActor () -> Item?, write: @escaping @MainActor (Item?) -> Void,
        labels: [Label]
    ) {
        let options = labels.map(\.option)
        self.init(
            items, read: read, write: write, captions: options.map(\.words),
            readsStates: options.contains(where: \.isFromState),
            icons: options.contains { $0.icon != nil } ? options.map(\.icon) : [])
        let leftOut = Set(options.flatMap(\.leftOut)).sorted()
        if !leftOut.isEmpty {
            complain("A Picker's option is its words and its picture: \(leftOut.joined(separator: ", ")) written on its label "
                + "\(leftOut.count == 1 ? "was" : "were") left out", code: .unsupportedContext)
        }
    }

    /// The selection crosses as the selected value's place in the list, worked
    /// out again at each build, and a selection reported comes back as its value.
    /// Design: docs/design/views/bindings.md#two-way-controls
    private init<Item: Equatable>(
        _ items: [Item], read: @escaping @MainActor () -> Item?, write: @escaping @MainActor (Item?) -> Void,
        captions: [@MainActor () -> String], readsStates: Bool = false, icons: [ImageSource?] = []
    ) {
        node = Node(contract: PickerContract.self)
        let words: @MainActor () -> [String] = { captions.map { $0() } }
        // Words from a state are read as the picker is described, which is their reader; the body writing it is none.
        if readsStates {
            node.readsWhenDescribed(writing: ChoiceElementContract.options.token) {
                $0.properties[ChoiceElementContract.options.token] = words().memberValue
            }
        } else {
            node.write(ChoiceElementContract.options, words())
        }
        if !icons.isEmpty { node.write(ChoiceElementContract.icons, icons) }
        (self.captions, self.icons) = (words, icons)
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
}

extension Picker {
    /// How the values are offered: `.menu`, the default - a field opening the
    /// list - `.segmented`, a row of segments, `.radio`, a radio button
    /// for each, or `.tabBar`, the platform's bar of tabs. A list opens only
    /// from a menu. Said where the picker is written: a style is chosen by it,
    /// `Style<Picker>(kind:)`, and gives none.
    ///
    ///     Picker(Span.allCases, selection: $span) { "\($0)" }
    ///         .kind(.segmented)
    public func kind(_ value: PickerKind) -> Modified {
        setValue(PickerContract.kind, value)
    }
}
