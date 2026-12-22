// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a view's insets stand and what they leave its content, the same on every host
/// (`SafeAreaInsetArithmetic.allocate`).
/// Design: docs/design/host/layout.md#insets-along-a-views-edges
@_spi(Host) public struct InsetAllocation: Equatable, Sendable {
    /// Where one inset stands: its layer, the ground it owns, and what it took of the safe rectangle.
    public struct Place: Equatable, Sendable {
        /// Where the inset's layer stands: against the safe rectangle the insets outside it left, as deep as it
        /// measured, no deeper than that rectangle; nothing deep where it takes nothing.
        public let layer: Rect

        /// The ground the inset owns - what its edge's material covers while rows pass under it: its layer, out to
        /// the room's edges the insets outside it left.
        public let ground: Rect

        /// How much of the safe rectangle it took: its depth and its spacing.
        public let reserved: Double

        /// The side it stands on.
        public let side: RoomSide
    }

    /// Each inset's place, in the order given: the outermost first.
    public let places: [Place]

    /// What stays safe for the content once every inset took its part.
    public let safe: Rect

    /// Where the content may draw: the room as it came, whatever the insets took.
    public let whole: Rect

    /// How far the ground of an inset inside them may reach: what their grounds and spacings left.
    public let ground: Rect

    /// The room content running under `sides` stands in: `safe`, reaching out to `whole` on each of those sides.
    public func room(under sides: Set<RoomSide>) -> Rect {
        var (top, left) = (safe.y, safe.x)
        var (bottom, right) = (safe.y + safe.height, safe.x + safe.width)
        if sides.contains(.top) { top = whole.y }
        if sides.contains(.left) { left = whole.x }
        if sides.contains(.bottom) { bottom = whole.y + whole.height }
        if sides.contains(.right) { right = whole.x + whole.width }
        return Rect(x: left, y: top, width: max(0, right - left), height: max(0, bottom - top))
    }

    /// The room the content stands in: `safe`, reaching out to `whole` on each edge it ignores the safe area on
    /// (`edges`, its start and end as `direction` lays them out).
    public func room(ignoring edges: SafeAreaEdges, direction: LayoutDirection) -> Rect {
        SafeAreaArithmetic.room(safe: safe, whole: whole, edges: edges, direction: direction)
    }
}
