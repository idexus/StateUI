// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// The scroll position and usable local rectangle at the time frames were collected.
@_spi(Host) public struct HostScrollViewport: Equatable, Sendable {
    let room: Rect
    let offset: Point
    let orientations: Orientations
    let direction: LayoutDirection

    /// Records both the position on screen and the content offset from the same layout pass.
    public init(room: Rect, offset: Point, orientations: Orientations, direction: LayoutDirection) {
        self.room = room
        self.offset = offset
        self.orientations = orientations
        self.direction = direction
    }

    func destination(for frame: Rect, alignment: ScrollAlignment, inset: Double) -> Point? {
        guard inset.isFinite, inset >= 0 else { return nil }
        func position(_ start: Double, _ length: Double, _ extent: Double, _ now: Double, _ alignment: ScrollAlignment) -> Double {
            let span = extent - 2 * inset
            let local = start - inset
            if alignment == .nearest && length > span {
                if local <= 0 && local + length >= span { return now }
                return max(0, now + (local > 0 ? local : local + length - span))
            }
            let delta = alignment.place(of: local, length: length, in: span, at: 0) ?? 0
            return max(0, now + delta)
        }
        var target = offset
        if orientations.contains(.vertical) {
            guard room.height > 2 * inset else { return nil }
            target.y = position(frame.y - room.y, frame.height, room.height, offset.y, alignment)
        }
        if orientations.contains(.horizontal) {
            guard room.width > 2 * inset else { return nil }
            let horizontal: ScrollAlignment = switch (direction, alignment) {
            case (.rightToLeft, .start): .end
            case (.rightToLeft, .end): .start
            default: alignment
            }
            target.x = position(frame.x - room.x, frame.width, room.width, offset.x, horizontal)
        }
        return target
    }
}
