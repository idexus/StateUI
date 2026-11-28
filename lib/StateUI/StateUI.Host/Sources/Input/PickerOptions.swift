// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A picker's options and its selected index as the tree writes them, the same on every host: the selection is written
/// only where the tree changed it or the options, so the user's own selection is never argued with.
/// Design: docs/design/host/runtime.md#typed-words
@_spi(Host) public struct PickerOptions: Sendable {
    /// The options last written.
    public private(set) var options: [String] = []

    /// A picker holding no options.
    public init() {}

    /// What `options` with `selectedIndex` - the tree's selection, `selectedIndexChanged` where the tree changed it -
    /// ask of the picker: the options where they changed, and whether the selection is written, and which: its
    /// place, or nil for none where no option stands there.
    public mutating func write(
        _ options: [String], selectedIndex: Int, selectedIndexChanged: Bool
    ) -> (options: [String]?, writesSelection: Bool, selectedIndex: Int?) {
        let changed = options != self.options
        if changed { self.options = options }
        let standing = options.indices.contains(selectedIndex) ? selectedIndex : nil
        return (changed ? options : nil, changed || selectedIndexChanged, standing)
    }
}

extension PickerOptions {
    /// How a picker made from `patch` offers its values - the control it is made as: a menu unless it says
    /// otherwise.
    /// Design: docs/design/views/controls.md#a-pickers-presentation
    public static func kind(made patch: HostPatch?) -> PickerKind {
        patch?.properties[PickerContract.kind.token]?.enumeration.flatMap(PickerKind.init(rawValue:)) ?? .menu
    }
}
