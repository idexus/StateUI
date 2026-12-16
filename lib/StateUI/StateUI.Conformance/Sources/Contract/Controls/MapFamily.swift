// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// `MapContract` on a host: a map shows the region the tree gives it and the one an act moves it to, the kind of map
/// and what the user may do with it as the tree says, and a click on it heard once.
@_spi(Host) public enum MapFamily: ConformanceFamily {
    public static let name = "Map"

    public static var cases: [ConformanceCase] {
        [
            MemberCases.standsAlone("Map"),
            ConformanceCase("aMapShowsTheRegionTheTreeGivesIt", proves: [
                VerdictSubject(MapContract.region),
            ]) { s in
                s.start { VStack { Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01),
                    radiusMeters: 5_000)).height(300).id("map") } }

                let shown = try s.held(MapContract.region, on: s.element("map"))
                s.expect(Self.shows(shown,
                    MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01), radiusMeters: 5_000)), true,
                         "shows \(String(describing: shown))")
            },
            ConformanceCase("anActMovesTheMapToARegion", proves: [
                VerdictSubject(MapContract.moveToRegion), VerdictSubject(MapContract.region),
            ], needs: [VerdictSubject(ClickElementContract.clicked, on: ButtonContract.self)]) { s in
                let map = Control<Map>()
                let moved = Received<String>()
                s.start {
                    VStack {
                        Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01),
                            radiusMeters: 5_000)).control(map).height(300).id("map")
                        Button("Kraków", policy: .ignoreWhileRunning) {
                            try await map.show(MapRegion(center: MapLocation(latitude: 50.06, longitude: 19.94),
                                radiusMeters: 2_000))
                            moved.values.append("moved")
                        }.id("move")
                    }
                }

                try s.perform(.activate, on: s.element("move"))
                s.settle { moved.values == ["moved"] }
                let krakow = MapRegion(center: MapLocation(latitude: 50.06, longitude: 19.94), radiusMeters: 2_000)
                try s.settle { Self.shows(try s.held(MapContract.region, on: s.element("map")), krakow) }
                s.expect(moved.values, ["moved"], "the act answered")
                let shown = try s.held(MapContract.region, on: s.element("map"))
                s.expect(Self.shows(shown, krakow), true, "shows \(String(describing: shown))")
            },
            ConformanceCase("aTapOnTheMapIsHeardWhereItFell", proves: [VerdictSubject(MapContract.locationClicked)]) { s in
                let heard = Received<MapLocation>()
                s.start {
                    VStack {
                        Map(region: MapRegion(center: MapLocation(latitude: 52.23, longitude: 21.01),
                            radiusMeters: 5_000))
                            .onLocationClicked { heard.values.append($0) }.height(300).id("map")
                    }
                }

                try s.perform(.tap(count: 1), on: s.element("map"))
                s.settle { !heard.values.isEmpty }
                s.expect(heard.values.count, 1, "heard once")
                if let location = heard.values.first {
                    s.expect(abs(location.latitude - 52.23) < 1 && abs(location.longitude - 21.01) < 1,
                             true, "the reported location lies near the displayed region")
                }
            },
            MemberCases.holds(MapContract.imagery, on: "Map", .standard, then: .satellite),
            MemberCases.holds(MapContract.isScrollEnabled, on: "Map", true, then: false),
            MemberCases.holds(MapContract.isZoomEnabled, on: "Map", true, then: false),
            MemberCases.holds(MapContract.showsTraffic, on: "Map", false, then: true),
            MemberCases.holds(MapContract.showsUserLocation, on: "Map", false, then: true),
        ]
    }

    /// Whether a map showing `shown` shows `asked`: within about a meter of its center and a percent of its radius,
    /// as a map's engine fits a region to its view.
    /// Design: docs/design/host/maps.md#what-a-map-shows
    static func shows(_ shown: MapRegion?, _ asked: MapRegion) -> Bool {
        guard let shown else { return false }
        return abs(shown.center.latitude - asked.center.latitude) < 0.00001
            && abs(shown.center.longitude - asked.center.longitude) < 0.00001
            && abs(shown.radiusMeters - asked.radiusMeters) <= asked.radiusMeters / 100
    }
}
