// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What one edge of a scroller's room shows, the same on every host: the word of the nearest view naming it and the
/// boundary its rows pass as they scroll - the surfaces over that edge, its ground and its one line.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@_spi(Host) public struct ScrollEdge: Equatable, Sendable {
    /// How rows passing the edge show.
    public let treatment: ScrollEdgeTreatment
    /// The surfaces over the edge, as the rows stand against them now.
    public let boundary: ScrollBoundary
}

/// The surfaces standing over the edges of a scroller's window, each told by how far in from the window's edge on its
/// side its outer and inner edges stand - one origin for every surface over it, whoever stood it.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
enum ScrollEdgeSurfaces {
    /// The surfaces over `window` on each side: each of `standing` - its ground, out to its outer edge, and its layer,
    /// in to its inner one - standing over the window's span along that side and reaching its edge or in past it - one
    /// beside the window, ending at its edge, from as far out as it stands - the outermost first.
    static func over(
        _ window: Rect, standing: [(side: RoomSide, ground: Rect, layer: Rect)]
    ) -> [RoomSide: [ScrollBoundary.Surface]] {
        var surfaces: [RoomSide: [ScrollBoundary.Surface]] = [:]
        for each in standing {
            if let surface = surface(each.ground, reaching: each.layer, on: each.side, over: window) {
                surfaces[each.side, default: []].append(surface)
            }
        }
        return surfaces.mapValues { $0.sorted { ($0.outer, $0.inner) < ($1.outer, $1.inner) } }
    }

    /// The bars of a room, as `whole` reaches past `safe` on each side.
    static func bars(whole: Rect, safe: Rect) -> [(side: RoomSide, ground: Rect, layer: Rect)] {
        let (right, bottom) = (whole.x + whole.width, whole.y + whole.height)
        let (safeRight, safeBottom) = (safe.x + safe.width, safe.y + safe.height)
        let bars: [(RoomSide, Rect)] = [
            (.top, Rect(x: whole.x, y: whole.y, width: whole.width, height: safe.y - whole.y)),
            (.bottom, Rect(x: whole.x, y: safeBottom, width: whole.width, height: bottom - safeBottom)),
            (.left, Rect(x: whole.x, y: whole.y, width: safe.x - whole.x, height: whole.height)),
            (.right, Rect(x: safeRight, y: whole.y, width: right - safeRight, height: whole.height)),
        ]
        return bars.filter { !$0.1.isEmpty }.map { (side: $0.0, ground: $0.1, layer: $0.1) }
    }

    /// The surface from `ground`'s outer edge to `layer`'s inner edge on `side`, each as far in from `window`'s edge
    /// there - less than nothing out past it; nil where it stands over none of the window's span or ends short of its
    /// edge.
    private static func surface(
        _ ground: Rect, reaching layer: Rect, on side: RoomSide, over window: Rect
    ) -> ScrollBoundary.Surface? {
        let spans = side.runsAcross
            ? ground.x < window.x + window.width && ground.x + ground.width > window.x
            : ground.y < window.y + window.height && ground.y + ground.height > window.y
        guard spans else { return nil }
        let (outer, inner): (Double, Double) = switch side {
        case .top: (ground.y - window.y, layer.y + layer.height - window.y)
        case .bottom: (window.y + window.height - ground.y - ground.height, window.y + window.height - layer.y)
        case .left: (ground.x - window.x, layer.x + layer.width - window.x)
        case .right: (window.x + window.width - ground.x - ground.width, window.x + window.width - layer.x)
        }
        return inner >= 0 && inner > outer ? ScrollBoundary.Surface(outer: outer, inner: inner) : nil
    }
}

extension Clearance {
    /// The depth kept clear on `side`.
    func depth(on side: RoomSide) -> Double {
        switch side {
        case .top: top
        case .left: left
        case .bottom: bottom
        case .right: right
        }
    }
}
