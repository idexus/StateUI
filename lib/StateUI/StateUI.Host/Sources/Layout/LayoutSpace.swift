// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The room a view lays its content in, as the view holding it hands it on, the same on every host: where its
/// content may draw, what stands clear of everything over it, and how far the ground of an inset at an edge may reach.
/// Design: docs/design/host/layout.md#the-contents-room
@_spi(Host) public struct LayoutSpace: Equatable, Sendable {
    /// Where the content may draw.
    public var whole: Rect
    /// What stands clear of everything over the room: its bars, a notch, the keyboard.
    public var safe: Rect
    /// How far an inset's ground may reach, as the toolkit's bars allow.
    public var ground: Rect
    /// The parts the platform keeps for itself inside the room.
    public var regions: [ReservedRegion]

    /// A space drawing in `whole`, clear in `safe`, its insets' ground reaching to `ground`, `regions` kept inside.
    public init(whole: Rect, safe: Rect, ground: Rect, regions: [ReservedRegion] = []) {
        (self.whole, self.safe, self.ground, self.regions) = (whole, safe, ground, regions)
    }

    /// The space as a child standing at `frame` holds it, in the child's own coordinates: each rectangle cut to the
    /// child, and the part of each region meeting it.
    public func localized(to frame: Rect) -> LayoutSpace {
        let local = { (rect: Rect) -> Rect? in
            let left = max(rect.x, frame.x), top = max(rect.y, frame.y)
            let right = min(rect.x + rect.width, frame.x + frame.width)
            let bottom = min(rect.y + rect.height, frame.y + frame.height)
            guard right >= left, bottom >= top else { return nil }
            return Rect(x: left - frame.x, y: top - frame.y, width: right - left, height: bottom - top)
        }
        let empty = Rect(x: 0, y: 0, width: 0, height: 0)
        return LayoutSpace(
            whole: local(whole) ?? empty, safe: local(safe) ?? empty, ground: local(ground) ?? empty,
            regions: regions.compactMap { region in
                local(region.frame).flatMap { $0.width > 0 && $0.height > 0 ? ReservedRegion(kind: region.kind, frame: $0) : nil }
            })
    }
}
