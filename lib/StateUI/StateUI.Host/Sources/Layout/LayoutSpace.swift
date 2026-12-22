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
    /// child, each axis on its own - one the child does not meet an edge of nothing on the side it stands on, so a
    /// child wholly under the bars keeps them over its top - and the part of each region meeting it.
    public func localized(to frame: Rect) -> LayoutSpace {
        let cut = { (from: Double, to: Double, low: Double, high: Double) -> (Double, Double) in
            (min(max(from, low), high), min(max(to, low), high))
        }
        let local = { (rect: Rect) -> Rect in
            let (left, right) = cut(rect.x, rect.x + rect.width, frame.x, frame.x + frame.width)
            let (top, bottom) = cut(rect.y, rect.y + rect.height, frame.y, frame.y + frame.height)
            return Rect(x: left - frame.x, y: top - frame.y, width: right - left, height: bottom - top)
        }
        return LayoutSpace(
            whole: local(whole), safe: local(safe), ground: local(ground),
            regions: regions.compactMap { region in
                let met = local(region.frame)
                return met.width > 0 && met.height > 0 ? ReservedRegion(kind: region.kind, frame: met) : nil
            })
    }
}
