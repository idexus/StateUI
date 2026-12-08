// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `IconPlacementElementContract` on a host: the side, the gap and the square a picture stands in beside an element's
/// words hold what the tree gives them and change as it does, on each element wearing the tier.
@_spi(Host) public enum IconPlacementElementFamily: ConformanceFamily {
    public static let name = "IconPlacementElement"

    public static var cases: [ConformanceCase] {
        ButtonFamily.written.proving(IconPlacementElementContract.self)
    }
}
