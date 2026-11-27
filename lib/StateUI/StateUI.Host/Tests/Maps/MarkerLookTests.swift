// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A marker of each kind wears one hue and one symbol on every host drawing it.
final class MarkerLookTests: XCTestCase {
    func testEachKindWearsItsHueAndSymbol() {
        XCTAssertEqual(MarkerLook(.generic), MarkerLook(hue: .red, symbol: nil))
        XCTAssertEqual(MarkerLook(.place), MarkerLook(hue: .blue, symbol: .building))
        XCTAssertEqual(MarkerLook(.saved), MarkerLook(hue: .yellow, symbol: .star))
        XCTAssertEqual(MarkerLook(.searchResult), MarkerLook(hue: .purple, symbol: .magnifyingGlass))
    }
}
