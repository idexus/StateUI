import StateUI

/// The platform's own map, with markers, a region to move to, and what it draws.
struct MapSample: SampleContent, ExampleContent {
    // listing: MapSample
    @State private var said = "Tap the map or a pin"

    @State private var map = Control<Map>()
    @State private var imagery = MapImagery.standard
    @State private var traffic = false
    @State private var showsMe = false
    @State private var locked = false

    /// The places the map marks.
    private static let places = [
        Place(name: "Wawel Castle", address: "Wawel 5", role: .place, latitude: 50.0540, longitude: 19.9354),
        Place(name: "Main Market Square", address: "Main Market Square 1/3", role: .searchResult,
              latitude: 50.0617, longitude: 19.9373),
    ]

    /// A place on the map: its name, where it stands, and what it is.
    private struct Place {
        let name: String
        let address: String
        let role: MapMarkerRole
        let latitude: Double
        let longitude: Double
    }
    // listing: end

    static let id = "map"
    static let title = "Map"
    static let summary = "The platform's own map, with markers on it - and the region an act away."

    /// Listed where there is a map: the platform's own, or one the gallery registers - GNOME and Windows have none.
    static func shows(_ device: Device) -> Bool { device.honors(MapContract.moveToRegion) }

    /// Held still: a map PANS, and the page's scroller would claim the drag -
    /// the rule every gesture sample follows.
    static let scrolls = false
    static let fills = true

    // listing: MapSample
    var body: some View {
        #if WEB && !WEBMAP
        // Google's map is a script from Google's site, run in the page; the
        // page the Gallery publishes runs none, so its place says what brings it.
        Text("The map appears here once a developer connects a Google Maps key.")
            .font(.size(13))
            .textColor(Palette.subtle)
            .textAlignment(horizontal: .center)
            .padding(24)
            .background(Palette.well)
        #else
        // The opening region is the INITIALIZER's, not an `.onCreated` act:
        // written here it is kept until the platform's map has connected,
        // while an act can land an instant too early and be overwritten
        // by the map's own opening view.
        let city = Map(region: MapRegion(center: MapLocation(latitude: 50.0617, longitude: 19.9373), radiusMeters: 1500))
            .control(map)
            // What the map draws, and whether the user may move it.
            .imagery(imagery)
            .showsTraffic(traffic)
            .showsUserLocation(showsMe)
            .isZoomEnabled(!locked)
            .isScrollEnabled(!locked)
            .markers {
                // Each place its own marker by its name, so a place put
                // before the others leaves them themselves.
                Self.places.map { place in
                    MapMarker(place.name, at: MapLocation(latitude: place.latitude, longitude: place.longitude))
                        .id(place.name)
                        .subtitle(place.address)
                        // What the marker stands for, which is what decides
                        // the icon the platform draws for it.
                        .role(place.role)
                        .onSelected { said = "marker: \(place.name)" }
                        .onDetailsClicked { said = "details: \(place.name)" }
                }
            }
            .onLocationClicked { location in
                said = "map: \(rounded(location.latitude)), \(rounded(location.longitude))"
            }

        GeometryReader { geometry in
            let beside = geometry.size.height < 360 && geometry.size.width > 280
            Grid {
                if beside {
                    ScrollView { options(stacked: true) }
                } else {
                    options(stacked: false)
                }

                Grid {
                    city
                    Text(said)
                        .font(.monospaced.size(12))
                        .textColor(Palette.accent)
                        .gridRow(1)
                }
                .rows(.fill, .automatic)
                .rowSpacing(8)
                .gridColumn(beside ? 1 : 0)
                .gridRow(beside ? 0 : 1)
            }
            .columns(beside ? [.fixed(132), .fill] : [.fill])
            .rows(beside ? [.fill] : [.automatic, .fill])
            .rowSpacing(12)
            .columnSpacing(12)
        }
        #endif
    }

    #if !WEB || WEBMAP
    private func options(stacked: Bool) -> some View {
        VStack {
            DebugInfoLabel()

            Stack(stacked ? .vertical : .horizontal) {
                Button("Old Town", policy: .cancelPrevious) {
                    try await map.show(
                        MapRegion(center: MapLocation(latitude: 50.0617, longitude: 19.9373), radiusMeters: 1500))
                }

                Button("Poland", policy: .cancelPrevious) {
                    try await map.show(
                        MapRegion(center: MapLocation(latitude: 52.1, longitude: 19.4), radiusMeters: 350_000))
                }

                // What it DRAWS, cycled so all three can be seen.
                Button(imagery == .standard ? "Street" : imagery == .satellite ? "Satellite" : "Hybrid") {
                    imagery =
                        imagery == .standard
                        ? .satellite
                        : imagery == .satellite ? .hybrid : .standard
                }
            }
            .spacing(8)
            .alignment(horizontal: .center)

            Stack(stacked ? .vertical : .horizontal) {
                SwitchRow("Traffic", $traffic)

                SwitchRow("Show me", $showsMe)
            }
            .spacing(16)
            .alignment(horizontal: .center)

            // Zoom and drag both off at once, which is what "locked" means to
            // a user.
            SwitchRow("Locked", $locked)
                .alignment(horizontal: .center)
        }
        .spacing(12)
    }
    #endif
    // listing: end

    var notes: (any View)? {
        VStack {
            Text("`Map` is drawn by the platform's own map where there is one - "
                + "`MKMapView` on Apple. Elsewhere, the Web included, the application "
                + "registers its own map with the host, the markers as its children - this "
                + "gallery registers Google's on Android and on the Web; where none is "
                + "registered, the host shows the map's name in its place.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Google's map draws its tiles with a key of the application's own, which "
                + "git keeps out of the repository. On the Web, "
                + "apps/Gallery/Platforms/Web/Page/google-maps-key.js says "
                + "`StateUI.googleMapsKey = \"your key\";`. On Android, "
                + "apps/Gallery/Platforms/Android/google-maps-key.properties, beside "
                + "build.gradle.kts, says `key=your key` - a key for Android apps, allowed "
                + "for dev.stateui.gallery - and the next build hands it to the map. The Web "
                + "page draws the map only when built with the Gallery's trait WebMap - "
                + "`stateui run --project apps/Gallery --host web --trait WebMap`; the page "
                + "the Gallery publishes is built without it.")
                .font(.size(12))
                .textColor(Palette.subtle)

            Text("Where the map opens is the initializer's: that region is kept until the "
                + "platform's map has connected, while the same move from `.onCreated` can "
                + "land an instant too early and be overwritten. Moving later is the act "
                + "the buttons perform - `show(_:)` through the map's handle, with the "
                + "radius in meters.")
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(8)
    }

    // listing: MapSample
    /// Four decimal places - about eleven meters - so a tapped point reads as
    /// a coordinate rather than a river of digits.
    private func rounded(_ degrees: Double) -> Double {
        (degrees * 10_000).rounded() / 10_000
    }
    // listing: end
}
