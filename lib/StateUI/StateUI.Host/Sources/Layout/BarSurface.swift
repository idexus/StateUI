// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One surface of a bar as its host reports it, the same on every host: whose actions it shows, the side and the
/// frame it stands at, whether it overlaps content or stands beside it, whether the toolkit's safe area holds its
/// depth already, and whether it takes part in a scroll edge's look. A bar spanning two panes is two surfaces' worth
/// to them: each stands under its own part.
/// Design: docs/design/host/layout.md#a-bars-surfaces
@_spi(Host) public struct BarSurface: Equatable, Sendable {
    /// The elements whose actions it shows.
    public var owners: [ElementID]
    /// The side of the room it stands at.
    public var side: RoomSide
    /// Where it stands, in the room's coordinates.
    public var frame: Rect
    /// Whether content runs under it, rather than standing beside it.
    public var overlapsContent: Bool
    /// Whether the toolkit's safe area holds its depth already.
    public var inNativeSafeArea: Bool
    /// Whether it takes part in a scroll edge's look.
    public var joinsScrollEdge: Bool

    /// A surface of `owners`' actions at `side`, standing at `frame`.
    public init(
        owners: [ElementID], side: RoomSide, frame: Rect, overlapsContent: Bool, inNativeSafeArea: Bool,
        joinsScrollEdge: Bool
    ) {
        (self.owners, self.side, self.frame) = (owners, side, frame)
        (self.overlapsContent, self.inNativeSafeArea, self.joinsScrollEdge) =
            (overlapsContent, inNativeSafeArea, joinsScrollEdge)
    }

    /// The surfaces at `side` standing over `viewport`, each cut to the viewport's span along that side: a surface
    /// over another pane, or at another side, stands over none of it.
    public static func over(_ viewport: Rect, on side: RoomSide, among surfaces: [BarSurface]) -> [BarSurface] {
        surfaces.compactMap { surface in
            guard surface.side == side else { return nil }
            let (start, end) = side.runsAcross
                ? (max(surface.frame.x, viewport.x), min(surface.frame.x + surface.frame.width, viewport.x + viewport.width))
                : (max(surface.frame.y, viewport.y), min(surface.frame.y + surface.frame.height, viewport.y + viewport.height))
            guard end > start else { return nil }
            var cut = surface
            cut.frame = side.runsAcross
                ? Rect(x: start, y: surface.frame.y, width: end - start, height: surface.frame.height)
                : Rect(x: surface.frame.x, y: start, width: surface.frame.width, height: end - start)
            return cut
        }
    }

    /// What `viewport`'s content keeps clear on each side of the surfaces over it: as deep as the deepest overlapping
    /// one reaches into it, counted once - a surface beside the content asks nothing, nor one the toolkit's safe
    /// area holds already, nor one meeting the viewport in no area of it - another row's, one touching its edge.
    public static func clearance(of viewport: Rect, among surfaces: [BarSurface]) -> Clearance {
        func reach(_ side: RoomSide) -> Double {
            over(viewport, on: side, among: surfaces)
                .filter { $0.overlapsContent && !$0.inNativeSafeArea && $0.frame.overlaps(viewport) }
                .map { surface -> Double in
                    let frame = surface.frame
                    return switch side {
                    case .top: frame.y + frame.height - viewport.y
                    case .bottom: viewport.y + viewport.height - frame.y
                    case .left: frame.x + frame.width - viewport.x
                    case .right: viewport.x + viewport.width - frame.x
                    }
                }
                .reduce(0) { max($0, min($1, side.runsAcross ? viewport.height : viewport.width)) }
        }
        return Clearance(top: reach(.top), left: reach(.left), bottom: reach(.bottom), right: reach(.right))
    }
}

extension Rect {
    /// Whether this rectangle and `other` share some area: touching along an edge shares none.
    fileprivate func overlaps(_ other: Rect) -> Bool {
        min(x + width, other.x + other.width) > max(x, other.x) && min(y + height, other.y + other.height) > max(y, other.y)
    }
}
