// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One report of a value dragged over its surface - what `onLocalDropUpdated(in:_:)` hands its handler.
///
///     .onLocalDropUpdated(in: area) { drop in
///         target = drop.phase == .changed ? drop.at : nil
///         if drop.phase == .ended { received = drop.value }
///     }
///
/// One arrives as the drag begins, one per movement, and one as it ends or is cancelled: preview on `.changed`,
/// perform the accepted operation on `.ended`, and clear the preview on `.cancelled`.
public struct LocalDropUpdate<Value> {
    /// The value its source gave as the drag began.
    public var value: Value

    /// How far along the drag is.
    public var phase: GesturePhase

    /// Where the drag is now, in the surface's own points from its top left.
    public var at: Point

    /// The surface's resolved reading direction.
    public var layoutDirection: LayoutDirection

    /// One report, from the value carried and the three values the surface tells of the drag.
    init(value: Value, phase: GesturePhase, at: Point, layoutDirection: LayoutDirection) {
        self.value = value
        self.phase = phase
        self.at = at
        self.layoutDirection = layoutDirection
    }
}

extension LocalDropUpdate: Equatable where Value: Equatable {}
extension LocalDropUpdate: Sendable where Value: Sendable {}
