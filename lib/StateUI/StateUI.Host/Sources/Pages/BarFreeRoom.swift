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

    /// The free room of a bar standing `start` and `end`: room saying no width is flexible.
    @MainActor
    public init(start: [BarPart], end: [BarPart]) {
        let flexible = { (part: BarPart) in if case .space = part { part.fixedWidth == nil } else { false } }
        self.init(start: start, end: end, isFlexibleRoom: flexible)
    }
}
