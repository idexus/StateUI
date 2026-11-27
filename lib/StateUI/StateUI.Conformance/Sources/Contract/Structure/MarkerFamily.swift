// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MarkerContract` on a host: a marker stands on its map where the tree puts it, with its label, address and kind, and a
/// click on it, or on its details, is heard.
@_spi(Host) public enum MarkerFamily: ConformanceFamily {
    public static let name = "Marker"

    public static var cases: [ConformanceCase] {
        [
            ConformanceCase("aPinStandsOnItsMapAsTheTreeSays", proves: [
                VerdictSubject(MarkerContract.self), VerdictSubject(MarkerContract.title), VerdictSubject(MarkerContract.subtitle),
                VerdictSubject(MarkerContract.kind), VerdictSubject(MarkerContract.location),
            ]) { s in
                s.start {
                    VStack {
                        Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01),
                            radiusMeters: 5_000)).markers {
                            Marker(at: MapLocation(latitude: 52.23,
                                longitude: 21.02)).title("Home").subtitle("Nowy Świat 1").kind(.place)
                        }.height(300)
                    }
                }
                let pin = try s.element(ofType: MarkerContract.nodeType)

                s.expect(try s.held(MarkerContract.title, on: pin), "Home")
                s.expect(try s.held(MarkerContract.subtitle, on: pin), "Nowy Świat 1")
                s.expect(try s.held(MarkerContract.kind, on: pin), .place)
                s.expect(try s.held(MarkerContract.location, on: pin), MapLocation(latitude: 52.23, longitude: 21.02))
            },
            ConformanceCase("aClickOnAPinAndOnItsDetailsIsHeard", proves: [
                VerdictSubject(MarkerContract.selected), VerdictSubject(MarkerContract.detailsClicked),
            ]) { s in
                let heard = Received<String>()
                s.start {
                    VStack {
                        Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01),
                            radiusMeters: 5_000)).markers {
                            Marker(at: MapLocation(latitude: 52.23, longitude: 21.02)).title("Home")
                                .onSelected { heard.values.append("pin") }
                                .onDetailsClicked { heard.values.append("details") }
                        }.height(300)
                    }
                }
                let pin = try s.element(ofType: MarkerContract.nodeType)

                try s.perform(.activate, on: pin)
                s.settle { heard.values == ["pin"] }
                try s.perform(.open, on: pin)
                s.settle { heard.values.count == 2 }
                s.expect(heard.values, ["pin", "details"])
            },
        ]
    }
}
