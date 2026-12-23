// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a scroller stands when the tree writes its offset, the same on every host.
/// Design: docs/design/host/layout.md#an-offset-the-tree-writes
extension ScrollArithmetic {
    /// What the tree's `offset` asks of a scroller standing at `standing` along `orientations`: the origin for one
    /// that scrolls neither way; nothing for no offset, one that is no number, or one it stands at already - the
    /// user's own scrolling coming back as the state it wrote; else the offset.
    public static func offsetWritten(_ offset: Point?, standing: Point, orientations: Orientations) -> Point? {
        guard !orientations.isEmpty else { return Point(x: 0, y: 0) }
        guard let offset, offset.x.isFinite, offset.y.isFinite, differs(offset, standing) else { return nil }
        return offset
    }

    /// `target` kept within what the scroller reaches: from its origin to `reach`.
    public static func kept(_ target: Point, reach: Point) -> Point {
        Point(x: min(max(target.x, 0), reach.x), y: min(max(target.y, 0), reach.y))
    }

    /// Where a scroller standing at `offset` stands once what it reaches moves from `before` to `after` - its content
    /// the same, its room or what it keeps clear moved: at its end still on each axis it stood at its end on, within
    /// half a point, where it reached anything; nil where it stays where it is.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    public static func keptAtEnd(_ offset: Point, reach before: Point, now after: Point) -> Point? {
        let atEnd = (x: ends(offset.x, before.x), y: ends(offset.y, before.y))
        let kept = Point(x: atEnd.x ? after.x : offset.x, y: atEnd.y ? after.y : offset.y)
        return differs(kept, offset) ? kept : nil
    }

    /// Whether a scroller at `offset`, reaching `reach`, stands at its end on either axis, within half a point, where it
    /// reaches anything.
    public static func standsAtEnd(_ offset: Point, reach: Point) -> Bool {
        ends(offset.x, reach.x) || ends(offset.y, reach.y)
    }

    private static func ends(_ offset: Double, _ reach: Double) -> Bool { reach > 0 && offset >= reach - 0.5 }

    /// Whether two offsets stand half a point or more apart on either axis.
    public static func differs(_ one: Point, _ other: Point) -> Bool {
        abs(one.x - other.x) >= 0.5 || abs(one.y - other.y) >= 0.5
    }
}
