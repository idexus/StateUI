// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MapMarkerContract` on a host: a marker stands on its map where the tree puts it, with its label, address and kind,
/// and a click on it, or on its details, is heard.
@_spi(Host) public enum MapMarkerFamily: ConformanceFamily {
    public static let name = "MapMarker"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aMapMarkerStandsOnItsMapAsTheTreeSays", proves: [
                VerdictSubject(MapMarkerContract.self), VerdictSubject(MapMarkerContract.title),
                VerdictSubject(MapMarkerContract.subtitle),
                VerdictSubject(MapMarkerContract.kind), VerdictSubject(MapMarkerContract.location),
            ]) { s in
                s.start {
                    VStack {
                        Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01),
                            radiusMeters: 5_000)).markers {
                            MapMarker(at: MapLocation(latitude: 52.23,
                                longitude: 21.02)).title("Home").subtitle("Nowy Świat 1").kind(.place)
                        }.height(300)
                    }
                }
                let marker = try s.element(ofType: MapMarkerContract.nodeType)

                s.expect(try s.held(MapMarkerContract.title, on: marker), "Home")
                s.expect(try s.held(MapMarkerContract.subtitle, on: marker), "Nowy Świat 1")
                s.expect(try s.held(MapMarkerContract.kind, on: marker), .place)
                s.expect(try s.held(MapMarkerContract.location, on: marker),
                    MapLocation(latitude: 52.23, longitude: 21.02))
            },
            ConformanceCase("aClickOnAMapMarkerAndOnItsDetailsIsHeard", proves: [
                VerdictSubject(MapMarkerContract.selected), VerdictSubject(MapMarkerContract.detailsClicked),
            ]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01),
                            radiusMeters: 5_000)).markers {
                            MapMarker(at: MapLocation(latitude: 52.23, longitude: 21.02)).title("Home")
                                .onSelected { heard.values.append("pin") }
                                .onDetailsClicked { heard.values.append("details") }
                        }.height(300)
                    }
                }
                let pin = try s.element(ofType: MapMarkerContract.nodeType)

                try s.perform(.activate, on: pin)
                s.settle { heard.values == ["pin"] }
                try s.perform(.open, on: pin)
                s.settle { heard.values.count == 2 }
                s.expect(heard.values, ["pin", "details"])
            },
        ]
    }
}
