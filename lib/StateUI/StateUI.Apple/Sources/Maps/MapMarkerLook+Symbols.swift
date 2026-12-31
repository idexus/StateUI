// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost

extension MapMarkerLook.Symbol {
    /// The SF Symbol drawn for the symbol on AppKit and UIKit - the icons Apple's platforms ship.
    /// Design: docs/design/host/maps.md#a-markers-look
    public var sfSymbol: String {
        switch self {
        case .building: "building.2.fill"
        case .star: "star.fill"
        case .magnifyingGlass: "magnifyingglass"
        }
    }
}
