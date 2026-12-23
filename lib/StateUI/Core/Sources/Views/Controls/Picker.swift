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
/// state, which the picker reads as it is described. Each value shows by the words its
/// `label:` gives it - its description unless given - or by a `Label`, its picture
/// beside its words wherever the picker's `.kind` can show one, `icon: nil` for a
/// value with none:
///
///     Picker(Section.allCases, selection: $section) { Label($0.title, icon: $0.icon) }
///         .kind(.tabBar)
///
/// The picker takes
/// `.textColor` but has no `.text`: the field shows the selected value's
/// words, or the placeholder while nothing is selected. Written in a menu,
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

    /// Whether each value is described by a label, which says a picture or that it has none.
    private(set) var saysPictures = false

    /// A picker offering `items`, each by the words its `label` gives it, with
    /// the one `selection` holds selected; the value the user selects is
    /// written into it.
    ///
    ///     Picker(Span.allCases, selection: $span) { "\($0)" }
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, shown and written back into.
    ///   - label: the words each value shows by; its description unless given.
    public init<Item: Equatable>(
        _ items: [Item], selection: Binding<Item>, label: (Item) -> String = { "\($0)" }
    ) {
        self.init(items, selection: selection, options: items.map { PickerOptionWritten(label($0)) })
    }

    /// A picker offering `items`, each by the `Label` its `label` gives it - its
    /// words with their picture, or the one `.shows(_:)` asks for - with the one
    /// `selection` holds selected; the value the user selects is written into
    /// it. A value with no picture says `icon: nil`. The picker
    /// shows them its own way: the words, the picture and the side of the
    /// words it is asked to stand on (`Label.iconSide`) are all it takes.
    ///
    ///     Picker(Section.allCases, selection: $section) { Label($0.title, icon: $0.icon) }
    ///         .kind(.segmented)
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, shown and written back into.
    ///   - label: the words and the picture each value shows by.
    public init<Item: Equatable>(_ items: [Item], selection: Binding<Item>, label: (Item) -> Label) {
        self.init(items, selection: selection, options: items.map { label($0).option })
        saysPictures = true
    }

    /// A picker offering `items`, each by the words its `label` gives it, with
    /// nothing selected while `selection` holds nil - the placeholder shows then -
    /// and the value the user selects written into it.
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, or nil, shown and written back into.
    ///   - label: the words each value shows by; its description unless given.
    public init<Item: Equatable>(
        _ items: [Item], selection: Binding<Item?>, label: (Item) -> String = { "\($0)" }
    ) {
        self.init(items, selection: selection, options: items.map { PickerOptionWritten(label($0)) })
    }

    /// The same, each value by the `Label` its `label` gives it, with nothing
    /// selected while `selection` holds nil.
    ///
    ///     Picker(Section.allCases, selection: $section) { Label($0.title, icon: $0.icon) }
    ///         .placeholder("Choose a section")
    ///
    /// - Parameters:
    ///   - items: the values to choose from, in the order they are offered.
    ///   - selection: the state holding the selected value, or nil, shown and written back into.
    ///   - label: the words and the picture each value shows by.
    public init<Item: Equatable>(_ items: [Item], selection: Binding<Item?>, label: (Item) -> Label) {
        self.init(items, selection: selection, options: items.map { label($0).option })
        saysPictures = true
    }

    private init<Item: Equatable>(_ items: [Item], selection: Binding<Item>, options: [PickerOptionWritten]) {
        let write: @MainActor (Item?) -> Void = { if let value = $0 { selection.wrappedValue = value } }
        self.init(items, read: { selection.wrappedValue }, write: write, options: options)
    }

    private init<Item: Equatable>(_ items: [Item], selection: Binding<Item?>, options: [PickerOptionWritten]) {
        let write: @MainActor (Item?) -> Void = { if let value = $0 { selection.wrappedValue = value } }
        self.init(items, read: { selection.wrappedValue }, write: write, options: options)
    }

    /// The selection crosses as the selected value's place in the list, worked
    /// out again at each build, and a selection reported comes back as its value.
    /// Design: docs/design/views/bindings.md#two-way-controls
    private init<Item: Equatable>(
        _ items: [Item], read: @escaping @MainActor () -> Item?, write: @escaping @MainActor (Item?) -> Void,
        options: [PickerOptionWritten]
    ) {
        node = Node(contract: PickerContract.self)
        // What a state says is read as the picker is described, which is its reader; the body writing it is none.
        let words: @MainActor () -> [String] = { options.map { $0.words() } }
        describe(ChoiceElementContract.options, words, fromState: options.contains(where: \.wordsFromState))
        icons = options.contains { $0.icon != nil } ? options.map(\.icon) : []
        if !icons.isEmpty { node.write(ChoiceElementContract.icons, icons) }
        let (sides, moving) = ({ @MainActor in options.map { $0.side() } }, options.contains(where: \.sideFromState))
        if moving || sides().contains(where: { $0 != .automatic }) {
            describe(PickerContract.iconSides, sides, fromState: moving)
        }
        captions = words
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
        let leftOut = Set(options.flatMap(\.leftOut)).sorted()
        if !leftOut.isEmpty {
            complain("A Picker's option is its words and its picture: \(leftOut.joined(separator: ", ")) written on its label "
                + "\(leftOut.count == 1 ? "was" : "were") left out", code: .unsupportedContext)
        }
    }

    /// `value` on `property`: written, or, `fromState`, read as the picker is described.
    private mutating func describe<Owner: WornContract, Value: HostRepresentable>(
        _ property: ElementProperty<Owner, Value>, _ value: @escaping @MainActor () -> Value, fromState: Bool
    ) {
        guard fromState else { return node.write(property, value()) }
        node.readsWhenDescribed(writing: property.token) { $0.properties[property.token] = value().memberValue }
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
