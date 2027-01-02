// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// Independently movable values for a custom `Layout`. Use a `Double` for a
/// single axis, a `Point` for a place, a `Rect` or `Insets` for four numbers.
/// For several axes of your own, list their writable key paths in order.
///
///     struct Orbit: LayoutParameters {
///         var turn = 0.0
///         var zoom = 1.0
///
///         static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
///     }
///
///     @State private var orbit = Orbit()
///
///     Layout(planets, id: \.name, parameters: $orbit) { … } placements: { context, orbit in … }
///         .interaction(
///             .value($orbit.turn, gesture: .translation(.horizontal, unit: .points(240)))
///                 .reversed(true).range(0...7).snaps(.every(1)))
///
///     orbit.zoom = 2                    // travels there, the turn going on as it was
///
/// The axes are what the hand and the program move independently; how many dimensions the layout itself has is
/// the arithmetic's. The host animates the parameters one lane an axis, in the order `axes` names them, and
/// carries nothing else of them: every stored property is an axis, and any other number is worked out of them.
/// Design: docs/design/views/layout.md#parameters-of-many-axes
public protocol LayoutParameters: LayoutAxes, ChannelValue {}

/// What a custom layout's arithmetic is placed by: its axes, each a number.
/// `LayoutParameters` are axes a state carries, which the user's hand and the
/// program move; a layout worked out of its room and its views alone is placed
/// by none, `NoLayoutParameters`. A type of the application's conforms to
/// `LayoutParameters`.
public protocol LayoutAxes: Equatable, Sendable {
    /// The axes, each a number of the parameters, in the order the host animates them.
    static var axes: [WritableKeyPath<Self, Double>] { get }

    /// Parameters each axis of which stands at its start: what the host's lanes write over.
    init()
}

/// The parameters of a custom layout placed by none: no axis, no state, and
/// nothing the hand or the program moves - what `Layout(items) { … }
/// placements: { context in … }` is placed by.
///
///     Layout(fields) { field in
///         TextField(field.text)
///     } placements: { context in
///         plan(context).placements
///     }
///
/// It is no `LayoutParameters`: such a layout has no `\.parameters` to read
/// and no axis to map, and no state can carry one.
public struct NoLayoutParameters: LayoutAxes {
    /// None.
    public static var axes: [WritableKeyPath<NoLayoutParameters, Double>] { [] }

    /// The one value there is.
    public init() {}
}

extension LayoutParameters {
    /// One lane an axis, in the order `axes` names them.
    public var carried: CarriedForm { .lanes(Self.axes.map { self[keyPath: $0] }) }

    /// And back, where there is one lane an axis.
    public init?(carried: CarriedForm) {
        guard case .lanes(let lanes) = carried, lanes.count == Self.axes.count else { return nil }

        self.init()
        for (axis, lane) in zip(Self.axes, lanes) { self[keyPath: axis] = lane }
    }

    /// One an axis.
    public static var lanes: Int { axes.count }
}

extension Double: LayoutParameters {
    /// The number itself, the one axis.
    public static var axes: [WritableKeyPath<Double, Double>] { [\.self] }
}

extension Point: LayoutParameters {
    /// Across, then down: `$place.x` is a number of its state's own, which the hand and a law move alone.
    public static var axes: [WritableKeyPath<Point, Double>] { [\.x, \.y] }

    /// The origin.
    public init() { self = .zero }
}

extension Rect: LayoutParameters {
    /// Left, top, width, height.
    public static var axes: [WritableKeyPath<Rect, Double>] { [\.x, \.y, \.width, \.height] }

    /// No size at the origin.
    public init() { self = .zero }
}

extension Insets: LayoutParameters {
    /// Start, top, end, bottom.
    public static var axes: [WritableKeyPath<Insets, Double>] { [\.start, \.top, \.end, \.bottom] }

    /// None on any edge.
    public init() { self.init(0) }
}
