// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// `Map`'s own properties, shared by the control and its `Style<Map>`.
public protocol MapProperties: PropertyContainer {}

extension MapProperties {
    /// How the world is drawn - streets, satellite photography, or both.
    public func kind(_ value: MapKind) -> Modified {
        setValue(MapContract.kind, value)
    }

    /// Whether a drag pans it.
    public func isScrollEnabled(_ value: Bool) -> Modified {
        setValue(MapContract.isScrollEnabled, value)
    }

    /// Whether a pinch zooms it.
    public func isZoomEnabled(_ value: Bool) -> Modified {
        setValue(MapContract.isZoomEnabled, value)
    }

    /// Whether the roads are colored by traffic.
    public func showsTraffic(_ value: Bool) -> Modified {
        setValue(MapContract.showsTraffic, value)
    }

    /// Whether the user's own position is drawn on it. That needs the
    /// platform's location permission: without
    /// `NSLocationWhenInUseUsageDescription` in its Info.plist on iOS, or
    /// `NSLocationUsageDescription` on macOS, the platform refuses the asking
    /// and the position is never drawn; Android needs the permission granted.
    public func showsUserLocation(_ value: Bool) -> Modified {
        setValue(MapContract.showsUserLocation, value)
    }
}

/// A map of the world, with markers on it.
///
///     Map()
///         .markers {
///             MapMarker(at: MapLocation(latitude: 52.2479, longitude: 21.0155))
///                 .title("Royal Castle")
///                 .subtitle("Plac Zamkowy 4")
///                 .onSelected { selected = "castle" }
///         }
///
/// The map pans, so give it room of its own - a grid row, a page that holds
/// still - rather than a place inside a ScrollView.
///
/// Where it looks is an act: put an `@Aim(Map.self)` on it with `.aim(_:)` and
/// call `map.show(_:)`. Where it opens
/// is the initializer below.
///
/// The platform's own map draws it where the platform ships one; elsewhere
/// the application registers its own map with the host, and until it does
/// the host shows its unsupported-control marker instead.
public struct Map: ElementView, MapProperties {
    /// The node this control describes.
    public var node: Node

    /// A map with no opening region or markers supplied.
    public init() {
        node = Node(contract: MapContract.self)
    }

    /// A map opening on a region.
    ///
    ///     Map(region: MapRegion(center: MapLocation(latitude: 52.2479, longitude: 21.0155), radiusMeters: 1500))
    ///
    /// Where a map opens belongs here, not in an act from `.onCreated`, which
    /// the platform's own opening region overwrites. Moving later is the act,
    /// `map.show(_:)`.
    ///
    /// - Parameter region: what the map opens on.
    public init(region: MapRegion) {
        node = Node(contract: MapContract.self)
        node.write(MapContract.region, region)
    }

    // MARK: The markers

    /// The markers on it, replacing whatever markers it held before. A `MapMarker` is not a
    /// view, and goes here and nowhere else.
    public func markers(@MapMarkerBuilder _ content: () -> [MapMarker]) -> Modified {
        var copy = self

        // The markers go before the context menu's slot, which stays last.
        // Design: docs/design/views/modifiers.md#slot-children
        copy.node.children.removeAll { $0.type == .mapMarker }
        let slots = copy.node.children.filter { $0.type == .contextMenu }
        copy.node.children.removeAll { $0.type == .contextMenu }
        copy.node.children += content().map { $0.node } + slots

        return copy
    }

    // MARK: Events

    /// Runs when the user taps the map itself - not a marker - with the place under the tap.
    ///
    ///     Map(region: city).onLocationTapped { place in pinned = place }
    public func onLocationTapped(_ handler: @escaping @MainActor (MapLocation) throws -> Void) -> Modified {
        onEvent(MapContract.locationTapped, handler)
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onLocationTapped(policy: GatePolicy, _ handler: @escaping ValueEventHandler<MapLocation>) -> Modified {
        onEvent(MapContract.locationTapped, policy: policy, handler)
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onLocationTapped(gate: Gate, _ handler: @escaping ValueEventHandler<MapLocation>) -> Modified {
        onEvent(MapContract.locationTapped, gate: gate, handler)
    }
}

/// A marker on the map, where it stands.
///
///     MapMarker(at: MapLocation(latitude: 52.2479, longitude: 21.0155))
///         .title("Royal Castle")
///         .subtitle("Plac Zamkowy 4")
///
/// Tapping the marker shows its title and subtitle in the platform's own
/// callout; `.onSelected` is the tap on the marker, `.onDetailsClicked`
/// the tap on that callout - its details.
public struct MapMarker: Element {
    /// The node this marker describes.
    public var node: Node

    /// A marker standing at `location`.
    ///
    /// - Parameter location: where it stands.
    public init(at location: MapLocation) {
        node = Node(contract: MapMarkerContract.self)
        node.write(MapMarkerContract.location, location)
    }

    /// Who this marker is among the map's others, so a marker put before it
    /// leaves it itself rather than dressing it as the next place; without one
    /// it is matched by its position.
    ///
    /// - Parameter value: distinct among the map's markers, and the same value
    ///   across renders.
    public func id(_ value: some Hashable) -> Self {
        var copy = self
        copy.node.identify(value)
        return copy
    }

    /// The callout's first line, in bold.
    public func title(_ value: String) -> Self {
        var copy = self
        copy.node.write(MapMarkerContract.title, value)
        return copy
    }

    /// The line under the title in the callout.
    public func subtitle(_ value: String) -> Self {
        var copy = self
        copy.node.write(MapMarkerContract.subtitle, value)
        return copy
    }

    /// What the marker stands for, which is what decides the icon the platform
    /// draws for it.
    public func kind(_ value: MapMarkerKind) -> Self {
        var copy = self
        copy.node.write(MapMarkerContract.kind, value)
        return copy
    }

    /// Fires when the marker is tapped. Observing only: it cannot keep the
    /// callout shut.
    public func onSelected(_ handler: @escaping @MainActor () throws -> Void) -> Self {
        var copy = self
        copy.node.addHandler(MapMarkerContract.selected, handler)
        return copy
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onSelected(policy: GatePolicy, _ handler: @escaping EventHandler) -> Self {
        var copy = self
        copy.node.addHandler(MapMarkerContract.selected, policy: policy, handler)
        return copy
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onSelected(gate: Gate, _ handler: @escaping EventHandler) -> Self {
        var copy = self
        copy.node.addHandler(MapMarkerContract.selected, gate: gate, handler)
        return copy
    }

    /// Fires when the callout above the marker - its details - is tapped: the
    /// place a navigation usually goes.
    public func onDetailsClicked(_ handler: @escaping @MainActor () throws -> Void) -> Self {
        var copy = self
        copy.node.addHandler(MapMarkerContract.detailsClicked, handler)
        return copy
    }

    /// The same, with a handler that awaits: its `policy` says what the event does when it comes
    /// again while a run is under way.
    public func onDetailsClicked(policy: GatePolicy, _ handler: @escaping EventHandler) -> Self {
        var copy = self
        copy.node.addHandler(MapMarkerContract.detailsClicked, policy: policy, handler)
        return copy
    }

    /// The same, through `gate`, which every handler and task written with it shares.
    public func onDetailsClicked(gate: Gate, _ handler: @escaping EventHandler) -> Self {
        var copy = self
        copy.node.addHandler(MapMarkerContract.detailsClicked, gate: gate, handler)
        return copy
    }
}

/// How the world is drawn.
public enum MapKind: Int32, Sendable, HostRepresentable {
    /// Roads and their names - the default.
    case standard = 0

    /// Photography from above, no names on it.
    case satellite = 1

    /// The photography with the roads drawn over it.
    case hybrid = 2
}

/// A point on the world, as an event reports one - the two values every map
/// answer carries.
public struct MapLocation: Equatable, Sendable, HostRepresentable {
    /// Degrees north of the equator, negative south of it.
    public var latitude: Double

    /// Degrees east of Greenwich, negative west of it.
    public var longitude: Double

    /// A place, by its two coordinates.
    ///
    /// - Parameter latitude: degrees north of the equator, negative south.
    /// - Parameter longitude: degrees east of Greenwich, negative west.
    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }

    /// The pair it crosses as - one `numbers` value, latitude then longitude.
    public var memberValue: MemberValue { .numbers([latitude, longitude]) }

    /// A place back from its pair - nil for anything else, so a report that
    /// will not read leaves the handler alone.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let pair = memberValue.numbers, pair.count == 2 else { return nil }

        self.latitude = pair[0]
        self.longitude = pair[1]
    }
}

/// The part of the world a map shows: the region around a place.
///
///     Map(region: MapRegion(center: MapLocation(latitude: 52.2479, longitude: 21.0155), radiusMeters: 1500))
///
/// It crosses as its three numbers - latitude, longitude, and the radius in
/// meters.
public struct MapRegion: Equatable, Sendable, HostRepresentable {
    /// The place in the middle.
    public var center: MapLocation

    /// The circle around the center the map shows whole, its shorter side
    /// spanning the circle's width, in meters - a plain number, its unit in
    /// its name.
    public var radiusMeters: Double

    /// A region, by its center and its radius.
    ///
    /// - Parameters:
    ///   - center: the place in the middle.
    ///   - radiusMeters: the circle around the center the map shows whole, in
    ///     meters.
    public init(center: MapLocation, radiusMeters: Double) {
        self.center = center
        self.radiusMeters = radiusMeters
    }

    /// Its three numbers, in order.
    public var memberValue: MemberValue { .numbers([center.latitude, center.longitude, radiusMeters]) }

    /// A region back from its three numbers - nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let numbers = memberValue.numbers, numbers.count == 3 else { return nil }

        self.init(center: MapLocation(latitude: numbers[0], longitude: numbers[1]), radiusMeters: numbers[2])
    }
}

// MARK: - The acts

extension Map {
    /// `kind` from a state, `$x`: the host shows each new kind of map as it stands, and no view is rebuilt for it.
    public func kind(_ state: Binding<MapKind>) -> Modified {
        twin(MapContract.kind, by: state)
    }

    /// `isScrollEnabled` from a state, `$x`: the host sets each new value as it stands.
    public func isScrollEnabled(_ state: Binding<Bool>) -> Modified {
        twin(MapContract.isScrollEnabled, by: state)
    }

    /// `isZoomEnabled` from a state, `$x`: the host sets each new value as it stands.
    public func isZoomEnabled(_ state: Binding<Bool>) -> Modified {
        twin(MapContract.isZoomEnabled, by: state)
    }

    /// `showsTraffic` from a state, `$x`: the host sets each new value as it stands.
    public func showsTraffic(_ state: Binding<Bool>) -> Modified {
        twin(MapContract.showsTraffic, by: state)
    }

    /// `showsUserLocation` from a state, `$x`: the host sets each new value as it stands.
    public func showsUserLocation(_ state: Binding<Bool>) -> Modified {
        twin(MapContract.showsUserLocation, by: state)
    }
}

extension Aim where Target == Map {
    /// Slides the map until it shows `region`.
    ///
    ///     @Aim(Map.self) private var map
    ///
    ///     Map(region: MapRegion(center: MapLocation(latitude: 52.2297, longitude: 21.0122), radiusMeters: 3000))
    ///         .aim(map)
    ///
    ///     Button("Old Town").onClicked(policy: .cancelPrevious) {
    ///         try await map.show(
    ///             MapRegion(center: MapLocation(latitude: 52.2497, longitude: 21.0135), radiusMeters: 800))
    ///     }
    ///
    /// For moving a map that is already up; where one opens is
    /// `Map(region:)`.
    ///
    /// - Parameter region: what the map is to show.
    /// - Throws: `StateUIError` when the aim is on no view or on two, or its
    ///   view is no longer shown.
    public func show(_ region: MapRegion) async throws {
        try await call(MapContract.moveToRegion, region)
    }
}

extension Control where Target == Map {
    /// Slides the map until it shows `region`.
    ///
    ///     @State private var map = Control<Map>()
    ///
    ///     Map(region: MapRegion(center: MapLocation(latitude: 52.2297, longitude: 21.0122), radiusMeters: 3000))
    ///         .control(map)
    ///
    ///     Button("Old Town").onClicked(policy: .cancelPrevious) {
    ///         try await map.show(
    ///             MapRegion(center: MapLocation(latitude: 52.2497, longitude: 21.0135), radiusMeters: 800))
    ///     }
    ///
    /// For moving a map that is already up; where one opens is `Map(region:)`.
    ///
    /// - Parameter region: what the map is to show.
    /// - Throws: `StateUIError.controlOnNoView` or `.controlOnSeveralViews` before anything is sent, and
    ///   `.notPerformed` where its view left before the host performed it.
    public func show(_ region: MapRegion) async throws {
        try await call(MapContract.moveToRegion, region)
    }
}

// A map's kind is a choice a property can be handed as `$x` - see StateChoice.
extension MapKind: StateChoice {}
