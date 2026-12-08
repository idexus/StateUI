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
            + Specimens.forms[ToggleContract.name, default: []].flatMap(toggles)
    }

    /// A toggle made as `specimen`, its picture beside its words: where it stands, how far, and - alone - how large.
    @MainActor static func toggles(_ specimen: String) -> [ConformanceCase] {
        let beside: [any Worn] = [Write(TextElementContract.text, "Go"), Write(IconElementContract.icon, "test_dot.png")]
        return [
            MemberCases.holds(IconPlacementElementContract.iconSide, on: specimen, .start, then: .top, with: beside),
            MemberCases.holds(IconPlacementElementContract.iconSpacing, on: specimen, 4, then: 12, with: beside),
            MemberCases.holds(IconPlacementElementContract.iconSize, on: specimen, 14, then: 22, with: [
                Write(TextElementContract.text, "Go"), Write(IconElementContract.icon, ImageSource.platform(.info)),
                Write(TextAndIconElementContract.shows, TextAndIconShown.iconOnly), Write(VisualElementContract.height, 60.0),
            ]),
        ]
    }
}
