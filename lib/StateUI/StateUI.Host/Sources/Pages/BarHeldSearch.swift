// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A bar standing a search's one field, the same on every host but UIKit, whose toolbars take the element's one view.
/// Design: docs/design/host/pages.md#a-bars-search
@_spi(Host) @MainActor public protocol SearchHolding: AnyObject {
    /// Another bar takes the search: this one lets its field go now, and holds none from now on.
    func letGoOfSearch()

    /// The program wrote the search's words, or it takes input now or no more: the bar stands it, and the magnifier it
    /// folds into, by what it holds now.
    func searchTurned()
}

extension SearchHolding {
    /// Nothing: a bar whose toolkit follows its field.
    public func searchTurned() {}
}

/// A search's field, which one bar holds at a time.
/// Design: docs/design/host/pages.md#a-bars-search
@_spi(Host) @MainActor public protocol BarHeldSearch: AnyObject {
    /// The bar standing it now, held weakly; nil for none.
    var holder: (any SearchHolding)? { get set }
}

extension BarHeldSearch {
    /// `bar` stands the search from now on: the bar that stood it lets it go first, so no bar lets go of a field
    /// another stands already.
    public func stands(on bar: any SearchHolding) {
        guard holder !== bar else { return }
        let before = holder
        holder = nil
        before?.letGoOfSearch()
        holder = bar
    }

    /// `bar` stands the search no more; one another bar took stays that bar's.
    public func leaves(_ bar: any SearchHolding) {
        if holder === bar { holder = nil }
    }
}
