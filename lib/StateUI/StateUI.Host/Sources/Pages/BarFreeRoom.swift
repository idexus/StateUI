// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a bar's free room goes, the same on every host: to each edge holding flexible room - its room takes it -
/// alike where both do, and between the edges where neither does.
/// Design: docs/design/host/pages.md#room-on-a-bar
@_spi(Host) public struct BarFreeRoom: Equatable, Sendable {
    /// Whether the edge at the bar's start takes it.
    public let start: Bool

    /// Whether the edge at the bar's end takes it.
    public let end: Bool

    /// Whether it stands between the edges: neither takes it.
    public var betweenEdges: Bool { !start && !end }

    /// The free room as said: `start` and `end` taking it or not.
    public init(start: Bool, end: Bool) {
        self.start = start
        self.end = end
    }

    /// The free room of a bar standing `start` at its start and `end` at its end, a part flexible room where
    /// `isFlexibleRoom` says.
    public init<Part>(start: [Part], end: [Part], isFlexibleRoom: (Part) -> Bool) {
        self.init(start: start.contains(where: isFlexibleRoom), end: end.contains(where: isFlexibleRoom))
    }

    /// Where a strip `width` wide stands its two runs, `start` and `end` wide, `inset` from its edges and from each
    /// other, read in `direction`: the start run at the reading's start, bounded by the room the end run leaves, the
    /// end run at its end, each widened by the free room it takes.
    /// Design: docs/design/host/pages.md#room-on-a-bar
    public func places(start: Double, end: Double, width: Double, inset: Double, direction: LayoutDirection)
        -> (start: (x: Double, width: Double), end: (x: Double, width: Double)) {
        let room = max(0, width - 3 * inset - end)
        let extra = max(0, room - start) / Double(max(1, (self.start ? 1 : 0) + (self.end ? 1 : 0)))
        let starts = min(start, room) + (self.start ? extra : 0)
        let ends = end + (self.end ? extra : 0)
        return direction == .rightToLeft
            ? ((width - inset - starts, starts), (inset, ends))
            : ((inset, starts), (width - inset - ends, ends))
    }

    /// The free room of a bar standing `start` and `end`: room saying no width is flexible, and so is the search
    /// where it stands as a field (`searchIsField`).
    @MainActor
    public init(start: [BarPart], end: [BarPart], searchIsField: Bool = false) {
        self.init(start: start, end: end) { part in
            switch part {
            case .space: part.fixedWidth == nil
            case .search: searchIsField
            case .group: false
            }
        }
    }
}
