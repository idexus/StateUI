// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A marker of each meaning wears one hue and one symbol on every host drawing it.
final class MarkerLookTests: XCTestCase {
    func testEachMeaningWearsItsHueAndSymbol() {
        XCTAssertEqual(MapMarkerLook(.generic), MapMarkerLook(hue: .red, symbol: nil))
        XCTAssertEqual(MapMarkerLook(.place), MapMarkerLook(hue: .blue, symbol: .building))
        XCTAssertEqual(MapMarkerLook(.saved), MapMarkerLook(hue: .yellow, symbol: .star))
        XCTAssertEqual(MapMarkerLook(.searchResult), MapMarkerLook(hue: .purple, symbol: .magnifyingGlass))
    }
}
