// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A marker's words are its face: written where it is made, they are the callout's first line the host is handed, and
/// a marker made without them is a pin with no words. What it stands for is its meaning; how a map draws the world,
/// its imagery.
@MainActor
final class MapMarkerTests: XCTestCase {
    func testAMarkersWordsStandInItsInitializer() {
        let place = MapLocation(latitude: 52.2479, longitude: 21.0155)
        let named = MapMarker("Royal Castle", at: place).subtitle("Plac Zamkowy 4").node
        XCTAssertEqual(named.properties[TextElementContract.text.token], .string("Royal Castle"))
        XCTAssertEqual(named.properties[MapMarkerContract.subtitle.token], .string("Plac Zamkowy 4"))
        XCTAssertEqual(named.properties[MapMarkerContract.location.token], place.memberValue)

        let pin = MapMarker(at: place).node
        XCTAssertNil(pin.properties[TextElementContract.text.token], "a pin with no words")
        XCTAssertEqual(pin.properties[MapMarkerContract.location.token], place.memberValue)
    }

    /// The words are an element's words, worn as every element wears them; the marker declares no words of its own.
    func testAMarkersWordsAreItsTextTier() {
        XCTAssertTrue(MapMarkerContract.tiers.contains { $0 == TextElementContract.self })
        XCTAssertFalse(MapMarkerContract.members.contains { $0.name == "title" })
    }

    /// What a marker stands for and how the map draws the world are each one member, by the word that says it.
    func testAMarkersMeaningAndAMapsImageryAreWrittenByTheirWords() {
        let place = MapLocation(latitude: 52.2479, longitude: 21.0155)
        let marker = MapMarker("Royal Castle", at: place).meaning(.place).node
        XCTAssertEqual(marker.properties[MapMarkerContract.meaning.token], MapMarkerMeaning.place.memberValue)
        XCTAssertEqual(MapMarkerContract.meaning.name, "meaning")

        let map = Map().imagery(.satellite).node
        XCTAssertEqual(map.properties[MapContract.imagery.token], MapImagery.satellite.memberValue)
        XCTAssertEqual(MapContract.imagery.name, "imagery")
    }
}
