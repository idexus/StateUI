// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How a map's marker of a meaning is drawn, the same on every host drawing one: its hue and the symbol it wears.
/// Design: docs/design/host/maps.md#a-markers-look
@_spi(Host) public struct MapMarkerLook: Equatable, Sendable {
    /// A marker's hue, drawn as the platform's own color of that name.
    public enum Hue: Sendable {
        /// A plain marker's.
        case red
        /// A place's.
        case blue
        /// One the user saved.
        case yellow
        /// One a search turned up.
        case purple
    }

    /// What a marker wears over its hue.
    public enum Symbol: Sendable, CaseIterable {
        /// A place's: a building.
        case building
        /// One the user saved: a star.
        case star
        /// One a search turned up: a magnifying glass.
        case magnifyingGlass
    }

    /// The marker's hue.
    public let hue: Hue

    /// The symbol the marker wears; none for a plain marker.
    public let symbol: Symbol?

    /// A look of `hue`, wearing `symbol`.
    public init(hue: Hue, symbol: Symbol?) {
        self.hue = hue
        self.symbol = symbol
    }

    /// The look of a marker meaning `meaning`.
    public init(_ meaning: MapMarkerMeaning) {
        switch meaning {
        case .generic: self.init(hue: .red, symbol: nil)
        case .place: self.init(hue: .blue, symbol: .building)
        case .saved: self.init(hue: .yellow, symbol: .star)
        case .searchResult: self.init(hue: .purple, symbol: .magnifyingGlass)
        }
    }
}
