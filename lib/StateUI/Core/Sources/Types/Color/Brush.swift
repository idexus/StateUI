// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A brush and its three kinds: one color, a gradient along a line, and a
// gradient out from a point, each crossing as its typed parts.
// Design: docs/design/types/brushes.md#as-a-host-is-handed-it

/// What a shape, an outline or a background is painted with.
///
///     .fill(.tomato)
///     .background(.linearGradient([
///         GradientStop(.cornflowerBlue, 0),
///         GradientStop(.indigo, 1),
///     ], from: Point(x: 0, y: 0), to: Point(x: 1, y: 1)))
///
/// A brush is where a gradient goes: `.background` takes one color or one of
/// these.
public struct Brush: Equatable, Sendable, HostRepresentable {
    /// Which of the three brushes this is, as the number that crosses; the
    /// kinds number from 1.
    /// Design: docs/design/types/vocabularies.md#a-kind-first
    enum Kind: Int32, Sendable {
        case solidColor = 1
        case linearGradient = 2
        case radialGradient = 3
    }

    let kind: Kind

    /// Nothing for a solid color, the start and end points of a linear
    /// gradient, the center and radius of a radial one.
    let geometry: [Double]

    /// The colors; one for a solid brush, whose offset does not cross.
    let stops: [GradientStop]

    private init(_ kind: Kind, geometry: [Double] = [], stops: [GradientStop]) {
        self.kind = kind
        self.geometry = geometry
        self.stops = stops
    }

    /// One color as a brush, as a host is handed a color where a property takes a brush. An application writes
    /// the `Color` itself, which every place taking a brush takes too.
    @_spi(Host) public static func solidColor(_ color: Color) -> Brush {
        Brush(.solidColor, stops: [GradientStop(color, 0)])
    }

    /// A gradient along a line.
    ///
    ///     .linearGradient([
    ///         GradientStop(.gold, 0),
    ///         GradientStop(.tomato, 1),
    ///     ], from: Point(x: 0, y: 0), to: Point(x: 1, y: 0))
    ///
    /// The points are fractions of the thing being painted, not device units:
    /// `Point(x: 0, y: 0)` is its top left corner and `Point(x: 1, y: 1)` its bottom right.
    /// Left unwritten they are `Point(x: 0, y: 0)` and `Point(x: 0, y: 1)`, which runs the
    /// gradient straight down.
    ///
    /// - Parameters:
    ///   - stops: the colors, and how far along each one sits.
    ///   - start: where the gradient begins.
    ///   - end: where it ends.
    public static func linearGradient(
        _ stops: [GradientStop],
        from start: Point = Point(x: 0, y: 0),
        to end: Point = Point(x: 0, y: 1)
    ) -> Brush {
        Brush(
            .linearGradient,
            geometry: [start.x, start.y, end.x, end.y],
            stops: stops)
    }

    /// A gradient out from a point.
    ///
    ///     .radialGradient([
    ///         GradientStop(.white, 0),
    ///         GradientStop(.steelBlue, 1),
    ///     ], center: Point(x: 0.3, y: 0.3), radius: 0.8)
    ///
    /// The center is a fraction of the thing being painted and the radius a
    /// fraction of its size.
    ///
    /// - Parameters:
    ///   - stops: the colors, from the center outwards.
    ///   - center: where the gradient starts from.
    ///   - radius: how far out it reaches.
    public static func radialGradient(
        _ stops: [GradientStop],
        center: Point = Point(x: 0.5, y: 0.5),
        radius: Double = 0.5
    ) -> Brush {
        Brush(.radialGradient, geometry: [center.x, center.y, radius], stops: stops)
    }

    /// The kind, then its geometry and its stops.
    public var memberValue: MemberValue {
        var values: [MemberValue] = [.enumeration(kind.rawValue)]

        switch kind {
        case .solidColor:
            values += stops.map { $0.color.memberValue }

        case .linearGradient, .radialGradient:
            values.append(.numbers(geometry))
            values += stops.flatMap { [.number($0.offset), $0.color.memberValue] }
        }

        return .values(values)
    }

    /// A brush back: its kind, then what that kind is made of, or a bare
    /// color as its one color - nil for anything else.
    /// - Parameter memberValue: what the host sent.
    public init?(memberValue: MemberValue) {
        // A color's state crosses as the color itself: its one color.
        if let color = Color(memberValue: memberValue) {
            self = .solidColor(color)
            return
        }
        guard let values = memberValue.values,
              let kind = values.first?.enumeration.flatMap(Kind.init(rawValue:))
        else { return nil }

        switch kind {
        case .solidColor:
            guard values.count == 2, let color = Color(memberValue: values[1]) else { return nil }

            self = .solidColor(color)

        case .linearGradient, .radialGradient:
            guard values.count >= 2, let geometry = values[1].numbers, values.count % 2 == 0 else {
                return nil
            }

            var stops: [GradientStop] = []

            for index in stride(from: 2, to: values.count, by: 2) {
                guard let offset = values[index].number,
                      let color = Color(memberValue: values[index + 1])
                else { return nil }

                stops.append(GradientStop(color, offset))
            }

            self.init(kind, geometry: geometry, stops: stops)
        }
    }
}
