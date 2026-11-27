// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A fill as every host reads what the tree sends: nothing, one color, or a gradient's stops over a geometry in
/// fractions of what it paints - its colors as the tree gives them, which a host turns into its toolkit's.
/// Design: docs/design/types/brushes.md#as-a-host-is-handed-it
@_spi(Host) public enum HostBrush: Equatable, Sendable {
    /// One stop of a gradient: where it stands, 0 to 1, and its color.
    public struct Stop: Equatable, Sendable {
        /// Where the stop stands along the gradient, 0 to 1.
        public let offset: Double

        /// Its color, as the tree gives it.
        public let color: MemberValue
    }

    /// Nothing painted.
    case none

    /// One color.
    case solid(MemberValue)

    /// Colors along the line from one point to another.
    case linear(from: Point, to: Point, stops: [Stop])

    /// Colors out from a center to a radius.
    case radial(center: Point, radius: Double, stops: [Stop])

    /// The brush the tree's `value` describes: a bare color is one color; a gradient's stops stand between 0
    /// and 1 in the order of their offsets - one at no number nowhere - its geometry what it gives - top to bottom,
    /// or from the middle to the edge, where it gives none; a gradient of one stop is its color, of none nothing.
    /// Design: docs/design/types/brushes.md#stops-in-order
    public init(_ value: MemberValue?) {
        if let value, value.color != nil {
            self = .solid(value)
            return
        }
        guard let parts = value?.values, let kind = parts.first?.enumeration else {
            self = .none
            return
        }
        if kind == 1 {
            self = parts.count > 1 && parts[1].color != nil ? .solid(parts[1]) : .none
            return
        }

        var stops: [Stop] = []
        var index = 2
        while index + 1 < parts.count, let offset = parts[index].number, parts[index + 1].color != nil {
            if !offset.isNaN { stops.append(Stop(offset: min(max(offset, 0), 1), color: parts[index + 1])) }
            index += 2
        }
        stops = stops.enumerated().sorted { ($0.element.offset, $0.offset) < ($1.element.offset, $1.offset) }.map(\.element)
        guard stops.count > 1 else {
            self = stops.first.map { .solid($0.color) } ?? .none
            return
        }
        let given = parts.count > 1 ? parts[1].numbers ?? [] : []
        func at(_ index: Int, _ standing: Double) -> Double { index < given.count ? given[index] : standing }
        self = kind == 3
            ? .radial(center: Point(x: at(0, 0.5), y: at(1, 0.5)), radius: at(2, 0.5), stops: stops)
            : .linear(from: Point(x: at(0, 0), y: at(1, 0)), to: Point(x: at(2, 0), y: at(3, 1)), stops: stops)
    }

    /// How far a radial gradient of `radius` reaches over a box `width` by `height`: a circle, its radius that
    /// fraction of the box's larger side, as far across as down.
    /// Design: docs/design/types/brushes.md#geometry-in-fractions
    public static func reach(of radius: Double, width: Double, height: Double) -> Double {
        max(width, height) * radius
    }

    /// Whether the brush is a gradient, which follows the size of what it paints.
    public var isGradient: Bool {
        switch self {
        case .linear, .radial: true
        case .none, .solid: false
        }
    }

    /// Whether the brush is one color nothing of which shows: a clear bar, which shows what is behind it as it is.
    /// Design: docs/design/types/brushes.md#as-a-host-is-handed-it
    public var isClear: Bool {
        guard case .solid(let color) = self, let argb = color.argb else { return false }
        return argb >> 24 == 0
    }

    /// The brush's color, or its first stop's: what a line of one color draws with it.
    public var firstColor: MemberValue? {
        switch self {
        case .none: nil
        case .solid(let color): color
        case .linear(_, _, let stops), .radial(_, _, let stops): stops.first?.color
        }
    }
}
