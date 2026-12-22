// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The room a scroller's content scrolls in - its own less what it keeps clear - the same on every host whose toolkit
/// tells the new reach only later: as that room turns, a scroller at its end stays at its end.
/// Design: docs/design/host/layout.md#a-scrollers-end
@_spi(Host) public struct ScrollerRoom {
    /// Where a scroller stands and the farthest it stands, counted from its first content clear.
    public typealias Standing = (offset: Point, reach: Point)

    /// The room having turned as the scroller was laid out: where it moves to, to stand at its end still.
    public struct Turn: Equatable, Sendable {
        /// Where the scroller moves to; nil where it stays where it stands.
        public let end: Point?
    }

    private var clearance = Clearance.none
    /// The room as the scroller was last laid out; nil before.
    private var room: Size?
    /// Where the scroller stood before what it keeps clear turned, until it is laid out again.
    private var before: Standing?

    /// A scroller not laid out yet.
    public init() {}

    /// Whether the scroller was laid out in any room yet.
    public var isLaidOut: Bool { room != nil }

    /// The scroller keeps `clearance` clear from its next layout on, standing at `standing` before its toolkit hears of it.
    public mutating func keepClear(_ clearance: Clearance, from standing: Standing) {
        guard clearance != self.clearance else { return }
        self.clearance = clearance
        if before == nil { before = standing }
    }

    /// The scroller was laid out in `size`, having stood at `standing` before: how its room turned, its reach grown by
    /// what the room lost - content come meanwhile moves nothing; nil where the room stands as it stood.
    public mutating func laidOut(in size: Size, from standing: Standing) -> Turn? {
        let now = Size(
            width: size.width - clearance.left - clearance.right, height: size.height - clearance.top - clearance.bottom)
        defer { (room, before) = (now, nil) }
        guard let was = room, was != now else { return nil }
        let stood = before ?? standing
        let reach = Point(
            x: max(0, stood.reach.x + was.width - now.width), y: max(0, stood.reach.y + was.height - now.height))
        return Turn(end: ScrollArithmetic.keptAtEnd(stood.offset, reach: stood.reach, now: reach))
    }
}
