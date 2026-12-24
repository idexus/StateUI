// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A picker's options - each its words and its picture - and its selected index as the tree writes them, the same on every host: the selection is written
/// only where the tree changed it or the options, so the user's own selection is never argued with.
/// Design: docs/design/host/runtime.md#typed-words
@_spi(Host) public struct PickerOptions: Sendable {
    /// The options last written.
    public private(set) var options: [ShownChoice] = []

    /// A picker holding no options.
    public init() {}

    /// What `options` with `selectedIndex` - the tree's selection, `selectedIndexChanged` where the tree changed it -
    /// ask of the picker: the options where they changed, and whether the selection is written, and which: its
    /// place, or nil for none where no option stands there.
    public mutating func write(
        _ options: [ShownChoice], selectedIndex: Int, selectedIndexChanged: Bool
    ) -> (options: [ShownChoice]?, writesSelection: Bool, selectedIndex: Int?) {
        let changed = options != self.options
        if changed { self.options = options }
        let standing = options.indices.contains(selectedIndex) ? selectedIndex : nil
        return (changed ? options : nil, changed || selectedIndexChanged, standing)
    }
}

extension PickerOptions {
    /// How a picker made from `patch` offers its values - the control it is made as: a menu unless it says
    /// otherwise.
    /// Design: docs/design/views/controls.md#a-pickers-kind
    public static func kind(made patch: HostPatch?) -> PickerKind {
        patch?.properties[PickerContract.kind.token]?.enumeration.flatMap(PickerKind.init(rawValue:)) ?? .menu
    }

    /// The members the options are made of, and the one selected among them.
    public static let members = PropertyList(
        ChoiceElementContract.options, ChoiceElementContract.icons, PickerContract.iconSides, TextAndIconElementContract.shows,
        ChoiceElementContract.optionNumbers, ChoiceElementContract.selectedIndex)

    /// The options `values` say, each its words and its picture; a control that draws one of the two alone (`oneOfTwo`) shows
    /// the words where both are asked for.
    /// Design: docs/design/views/controls.md#a-pickers-options
    @MainActor
    public static func offered<Realized>(by values: ElementValues<Realized>, oneOfTwo: Bool = false) -> [ShownChoice] {
        offered(
            values[ChoiceElementContract.options] ?? [], icons: values[ChoiceElementContract.icons] ?? [],
            sides: values[PickerContract.iconSides] ?? [], shows: values[TextAndIconElementContract.shows], oneOfTwo: oneOfTwo,
            numbers: values[ChoiceElementContract.optionNumbers] ?? [])
    }

    static func offered(
        _ words: [String], icons: [ImageSource?], sides: [IconSide] = [], shows: TextAndIconShown?, oneOfTwo: Bool = false,
        numbers: [Int] = []
    ) -> [ShownChoice] {
        words.enumerated().map { place, words in
            ShownChoice(
                words, picture: picture(at: place, of: icons), side: sides.indices.contains(place) ? sides[place] : .automatic,
                shows: shows, oneOfTwo: oneOfTwo, number: numbers.indices.contains(place) ? numbers[place] : 0)
        }
    }

    /// The picture of the option at `place` among `icons`, each named for the theme in force as it crossed; nil where it has
    /// none.
    static func picture(at place: Int, of icons: [ImageSource?]) -> HostPicture? {
        icons.indices.contains(place) ? HostPicture(icons[place], dark: false) : nil
    }
}
