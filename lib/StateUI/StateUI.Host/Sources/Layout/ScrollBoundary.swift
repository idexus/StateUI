// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What one edge of a scroller's room shows as its rows pass the surfaces standing over that edge - a bar, insets -
/// the same on every host: surfaces touching one another share one ground, a gap between them is no ground, and the
/// one line stands along the innermost. Distances count in from the scroller's room edge on that side.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@_spi(Host) public struct ScrollBoundary: Equatable, Sendable {
    /// One surface over the edge: how far in its outer edge and its inner edge stand.
    public struct Surface: Equatable, Sendable {
        /// How far in its outer edge stands.
        public var outer: Double
        /// How far in its inner edge stands.
        public var inner: Double

        /// A surface from `outer` to `inner`.
        public init(outer: Double, inner: Double) {
            (self.outer, self.inner) = (outer, inner)
        }
    }

    /// Surfaces touching or overlapping one another - one ground under them - and whether rows pass under them.
    public struct Group: Equatable, Sendable {
        /// How far in the outermost of them stands.
        public let outer: Double
        /// How far in the innermost of them reaches.
        public let inner: Double
        /// Whether rows pass under them, so their ground shows.
        public let covered: Bool
    }

    /// The groups, the outermost first.
    public let groups: [Group]

    /// Where the one line along the boundary stands: the innermost surface's inner edge; nil for no surface.
    public let line: Double?

    /// Whether rows pass the innermost surface, so the boundary shows its edge.
    public var covered: Bool { groups.last?.covered ?? false }

    /// The boundary of `surfaces`, the outermost first, over content whose edge rests `resting` in and has scrolled
    /// `scrolled` past that (`ScrollBoundary.scrolled`); nil for content that scrolls not at all, which stands under
    /// every surface it runs under. Where the content runs under them (`runsUnder`), a group is covered while the
    /// content's edge stands past its inner edge; where they stand beside it, the innermost shows its edge while the
    /// content goes on past its rest.
    public init(surfaces: [Surface], resting: Double, scrolled: Double?, runsUnder: Bool) {
        var runs: [(outer: Double, inner: Double)] = []
        for surface in surfaces where surface.inner > surface.outer {
            if let last = runs.last, surface.outer <= last.inner + Self.touching {
                runs[runs.count - 1].inner = max(last.inner, surface.inner)
            } else {
                runs.append((surface.outer, surface.inner))
            }
        }
        let edge = scrolled.map { resting - $0 } ?? -.infinity
        groups = runs.enumerated().map { index, run in
            let covered = runsUnder
                ? edge < run.inner - Self.touching
                : index == runs.count - 1 && (scrolled ?? 0) > Self.touching
            return Group(outer: run.outer, inner: run.inner, covered: covered)
        }
        line = runs.last?.inner
    }

    /// How far content standing at `offset` - counted from its first content clear, left to right - has scrolled
    /// past its rest at `side`, its end standing at `reach`: from the top or the left, how far it went on; from the
    /// bottom or the right, how far it stands short of its end.
    public static func scrolled(at side: RoomSide, offset: Point, reach: Point) -> Double {
        switch side {
        case .top: offset.y
        case .left: offset.x
        case .bottom: reach.y - offset.y
        case .right: reach.x - offset.x
        }
    }

    /// How close two edges stand and still touch, as a scroller's offset is read: half a point.
    static let touching = 0.5
}
