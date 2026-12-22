// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where a placing run stands a ZStack's children, the same on every host; the order it draws them in is
/// `DrawingOrderArithmetic`'s.
/// Design: docs/design/host/layout.md#a-placing-run
extension HostPlacements {
    /// Where the run stands child `index` in `room`, no size below nothing: right to left, turned about the room's
    /// middle, as a stack's places are.
    /// Design: docs/design/host/layout.md#right-to-left
    public func place(of index: Int, in room: Rect) -> Rect {
        Self.stands(places[index].bounds, in: room, direction: direction)
    }

    /// Where a view a run gave `bounds` stands in `room`, by the direction the run is placed in.
    static func stands(_ bounds: Rect, in room: Rect, direction: LayoutDirection) -> Rect {
        direction.places(written(bounds), in: room)
    }

    private static func written(_ bounds: Rect) -> Rect {
        Rect(x: bounds.x, y: bounds.y, width: max(0, bounds.width), height: max(0, bounds.height))
    }

    /// The place the run wrote for child `index`, left to right, no size below nothing - for a toolkit that stands a
    /// view from the room's right edge itself where the run stands right to left.
    public func writtenPlace(of index: Int) -> Rect {
        Self.written(places[index].bounds)
    }

    /// How child `index` is drawn over its place: moved, turned and sized about its center - right to left, its move
    /// along and its turn the other way, the mirror of what the run wrote.
    public func drawing(of index: Int) -> HostDrawingTransform {
        let placement = places[index]
        let turned = direction == .rightToLeft ? -1.0 : 1
        return HostDrawingTransform(
            translationX: placement.translationX * turned,
            translationY: placement.translationY,
            rotation: placement.rotation * turned,
            scaleX: placement.scaleX,
            scaleY: placement.scaleY)
    }
}
