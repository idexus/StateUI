// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Which tab a tabbed view shows, the same on every host: none selected until the tree or the user selects one; a tab
/// the tree asks for anew is selected; the user's selection stands where it is another tab there is.
/// Design: docs/design/host/pages.md#tabs
@_spi(Host) public struct TabSelection: Equatable, Sendable {
    /// The tab selected; nil until one is.
    public private(set) var selected: Int?

    /// No tab selected yet.
    public init() {}

    /// The tab shown: the selected one, else the first.
    public var shown: Int {
        selected ?? 0
    }

    /// The tab shown among `count` tabs: the selected one where it is still there, else the last there is - what the
    /// view shows and its row marks alike; nil where there are none.
    public func shown(among count: Int) -> Int? {
        count > 0 ? min(max(shown, 0), count - 1) : nil
    }

    /// The tree asks for `requested`: whether the selection changed.
    public mutating func request(_ requested: Int?) -> Bool {
        guard let requested, requested != selected else { return false }

        selected = requested
        return true
    }

    /// The user selects tab `index` of `count`: the tab shown before, where the selection changed; nil where it did
    /// not.
    public mutating func select(_ index: Int, of count: Int) -> Int? {
        // The tab shown among those there are: a selected one that went is not what was shown.
        guard let previous = shown(among: count), index != previous, (0..<count).contains(index) else { return nil }

        selected = index
        return previous
    }
}
