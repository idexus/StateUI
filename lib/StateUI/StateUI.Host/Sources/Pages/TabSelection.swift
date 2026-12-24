// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Which tab a tabbed view shows, the same on every host: none selected until the tree or the user selects one; a tab
/// the tree asks for anew is selected; the user's selection stands where it is another tab there is; the tab shown
/// stays shown as the tabs move.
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

    /// The tab told the tree last, where it named none there is; nil once it names one.
    public private(set) var told: Int?

    /// The tabs asked among last, by their elements.
    private var tabs: [ElementID] = []

    /// The tree asks `requested` among `tabs`, by their elements - an index, -1 for a selection naming no tab there
    /// is, nil for none said: whether the selection changed, and the tab to tell the tree where it named none while
    /// tabs stand - the one shown, once, until it names a tab again. The tab shown moves with its element first.
    /// Design: docs/design/host/pages.md#tabs
    public mutating func ask(_ requested: Int?, among tabs: [ElementID]) -> (changed: Bool, tell: Int?) {
        let followed = follow(tabs)
        guard let requested else { return (followed, nil) }
        guard requested < 0 else {
            told = nil
            return (request(requested) || followed, nil)
        }
        guard let shown = shown(among: tabs.count), shown != told else { return (followed, nil) }
        told = shown
        return (followed, shown)
    }

    /// The tabs stand as `tabs` now: the tab shown is selected at its new place where it is still there; where it went, the
    /// one shown in its place is, and stays so as others come.
    private mutating func follow(_ tabs: [ElementID]) -> Bool {
        defer { self.tabs = tabs }
        guard let before = shown(among: self.tabs.count), let instead = shown(among: tabs.count) else { return false }
        let place = tabs.firstIndex(of: self.tabs[before]) ?? instead
        guard place != shown else { return false }

        selected = place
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
