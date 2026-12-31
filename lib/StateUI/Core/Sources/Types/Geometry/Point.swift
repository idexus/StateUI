// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// A point.
///
/// Where a gesture happened in the view's own coordinates, where a polygon
/// turns a corner, or where a gradient begins. Its units belong to the property
/// that reads it.
public struct Point: Equatable, Sendable {
    /// How far across, from the left edge. Device units where the property
    /// reading it works in those - a pointer's position, a polygon's corner -
    /// and a fraction of the view where it works in fractions, as a gradient's
    /// start and end points do.
    public var x: Double

    /// How far down, from the top edge, read the same way.
    public var y: Double

    /// A point `x` across and `y` down.
    ///
    ///     Polygon([Point(x: 20, y: 0), Point(x: 40, y: 40), Point(x: 0, y: 40)])
    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    /// The origin: both numbers 0.
    ///
    ///     @State private var offset = Point.zero
    ///
    /// As a place it is the top left corner; as a distance - a drag so far, a
    /// scroller's offset - it is no distance at all.
    public static let zero = Point(x: 0, y: 0)
}

extension Point: HostRepresentable {
    /// Across, then down: one pair of numbers - what a pointer's position
    /// crosses as.
    public var memberValue: MemberValue { .numbers([x, y]) }

    /// A point back from its pair - nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        guard let pair = memberValue.numbers, pair.count == 2 else { return nil }

        self.init(x: pair[0], y: pair[1])
    }

    /// Points cross as one flat run of numbers, x then y for each point - a
    /// polygon's or a polyline's corners.
    /// - Parameter list: the points, in order.
    public static func memberValue(of list: [Point]) -> MemberValue {
        .numbers(list.flatMap { [$0.x, $0.y] })
    }

    /// The points back from their run of pairs - nil for an odd run or for
    /// anything else.
    /// - Parameter value: what the host sent.
    public static func list(from value: MemberValue) -> [Point]? {
        guard let numbers = value.numbers, numbers.count.isMultiple(of: 2) else { return nil }

        return stride(from: 0, to: numbers.count, by: 2).map { Point(x: numbers[$0], y: numbers[$0 + 1]) }
    }
}
