// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A marker's words are its face: written where it is made, they are the callout's first line the host is handed, and
/// a marker made without them is a pin with no words.
@MainActor
final class MapMarkerTests: XCTestCase {
    func testAMarkersWordsStandInItsInitializer() {
        let place = MapLocation(latitude: 52.2479, longitude: 21.0155)
        let named = MapMarker("Royal Castle", at: place).subtitle("Plac Zamkowy 4").node
        XCTAssertEqual(named.properties[MapMarkerContract.title.token], .string("Royal Castle"))
        XCTAssertEqual(named.properties[MapMarkerContract.subtitle.token], .string("Plac Zamkowy 4"))
        XCTAssertEqual(named.properties[MapMarkerContract.location.token], place.memberValue)

        let pin = MapMarker(at: place).node
        XCTAssertNil(pin.properties[MapMarkerContract.title.token], "a pin with no words")
        XCTAssertEqual(pin.properties[MapMarkerContract.location.token], place.memberValue)
    }
}
