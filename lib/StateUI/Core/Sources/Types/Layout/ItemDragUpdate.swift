// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One view the hand holds by itself over a placement layout, as `onItemDragUpdated` is told it: whether the hand takes
/// it, moves it or lets it go, the identity of the item it shows, where the hand is, the bounds, how long the hand has
/// stood still, how fast it goes, and the item whose view it is over.
///
///     .onItemDragUpdated { drag in
///         if drag.phase == .changed, let over = drag.over { move(drag.id, before: over) }
///         if drag.at.x > drag.bounds.width - 24, drag.still >= .milliseconds(500) { turnTheBoard() }
///     }
public struct ItemDragUpdate<ID: Hashable> {
    /// Whether the hand takes the view, moves it or stands, or lets it go - or it was taken away.
    public let phase: GesturePhase

    /// The identity of the item whose view the hand holds.
    public let id: ID

    /// Where the hand is, in the bounds the arithmetic is handed.
    public let at: Point

    /// The bounds the arithmetic is handed, as `LayoutPlacementContext.bounds`.
    public let bounds: Rect

    /// How long the hand has stood still; nought as it moves.
    public let still: Duration

    /// How fast the hand goes, in device units a second, in the bounds - at an end, as fast as it lifted; nought as it takes
    /// the view.
    public let velocity: Point

    /// The identity of the item whose place stands under the hand, on top there, the held one passed over - where
    /// its view rests, not where it is drawn on its way; nil over none.
    public let over: ID?
}

extension ItemDragUpdate: Sendable where ID: Sendable {}

extension ItemDragUpdate: Equatable {}
