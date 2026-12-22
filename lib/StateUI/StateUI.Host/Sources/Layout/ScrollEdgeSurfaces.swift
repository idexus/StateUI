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
    /// The inset layers standing over the edge, the outermost first, by their mounts.
    let layers: [UInt64]
}

/// One surface over an edge of a scroller's window: where its ground and its layer stand, how far in from the window's
/// edge they reach, and the inset layer standing it, by its mount - none for a room's bar.
struct EdgeSurface: Equatable {
    let ground: Rect
    let layer: Rect
    let owner: UInt64?
    let reach: ScrollBoundary.Surface
}

/// The surfaces standing over the edges of a scroller's window, each told by how far in from the window's edge on its
/// side its outer and inner edges stand - one origin for every surface over it, whoever stood it.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
enum ScrollEdgeSurfaces {
    /// The surfaces over `window` on each side: each of `standing` - its ground, out to its outer edge, and its layer,
    /// in to its inner one - standing over the window's span along that side and reaching its edge or in past it - one
    /// beside the window, ending at its edge, from as far out as it stands - the outermost first.
    static func over(
        _ window: Rect, standing: [Standing]
    ) -> [RoomSide: [EdgeSurface]] {
        var surfaces: [RoomSide: [EdgeSurface]] = [:]
        for each in standing {
            guard let reach = surface(each.ground, reaching: each.layer, on: each.side, over: window) else { continue }
            surfaces[each.side, default: []].append(
                EdgeSurface(ground: each.ground, layer: each.layer, owner: each.owner, reach: reach))
        }
        return surfaces.mapValues(outermostFirst)
    }

    /// `surfaces` from the outermost in.
    static func outermostFirst(_ surfaces: [EdgeSurface]) -> [EdgeSurface] {
        surfaces.sorted { ($0.reach.outer, $0.reach.inner) < ($1.reach.outer, $1.reach.inner) }
    }

    /// A surface where it stands in a room: at a side, its ground, its layer, and the inset layer standing it.
    typealias Standing = (side: RoomSide, ground: Rect, layer: Rect, owner: UInt64?)

    /// The grounds the inset layers among `surfaces` draw at `side` as `edge` stands, by their mounts: one for each
    /// covered run of surfaces touching one another, by the innermost of them - under the insets it touches, out to a
    /// bar outside them, which draws its own - in `hue`. None for an edge showing nothing.
    static func grounds(
        of surfaces: [EdgeSurface], at side: RoomSide, under edge: ScrollEdge, hue: MemberValue?
    ) -> [UInt64: InsetGround] {
        guard edge.treatment != .none else { return [:] }
        return edge.boundary.groups.reduce(into: [:]) { grounds, group in
            let run = surfaces.filter { $0.reach.outer >= group.outer && $0.reach.inner <= group.inner }
            guard group.covered, let innermost = run.last(where: { $0.reach.inner == group.inner }),
                  let owner = innermost.owner else { return }
            let bar = run.filter { $0.owner == nil }.map(\.reach.inner).max()
            let depth = group.inner - (bar ?? group.outer)
            let (ground, layer) = (innermost.ground, innermost.layer)
            let (across, down) = (ground.x - layer.x, ground.y - layer.y)
            let frame = switch side {
            case .top: Rect(x: across, y: layer.height - depth, width: ground.width, height: depth)
            case .bottom: Rect(x: across, y: 0, width: ground.width, height: depth)
            case .left: Rect(x: layer.width - depth, y: down, width: depth, height: ground.height)
            case .right: Rect(x: 0, y: down, width: depth, height: ground.height)
            }
            grounds[owner] = InsetGround(
                side: side, frame: frame, treatment: edge.treatment, holdsLine: group.inner == edge.boundary.line,
                hue: hue)
        }
    }

    /// The bars of a room, as `whole` reaches past `safe` on each side - and at the top and the foot, where nothing
    /// stands over the room, the bar its host may stand outside it, touching its edge: a host without one shows none.
    static func bars(whole: Rect, safe: Rect) -> [Standing] {
        let (right, bottom) = (whole.x + whole.width, whole.y + whole.height)
        let (safeRight, safeBottom) = (safe.x + safe.width, safe.y + safe.height)
        let bars: [(RoomSide, Rect)] = [
            (.top, safe.y > whole.y ? Rect(x: whole.x, y: whole.y, width: whole.width, height: safe.y - whole.y)
                : Rect(x: whole.x, y: whole.y - 1, width: whole.width, height: 1)),
            (.bottom, safeBottom < bottom ? Rect(x: whole.x, y: safeBottom, width: whole.width, height: bottom - safeBottom)
                : Rect(x: whole.x, y: bottom, width: whole.width, height: 1)),
            (.left, Rect(x: whole.x, y: whole.y, width: safe.x - whole.x, height: whole.height)),
            (.right, Rect(x: safeRight, y: whole.y, width: right - safeRight, height: whole.height)),
        ]
        return bars.filter { !$0.1.isEmpty }.map { (side: $0.0, ground: $0.1, layer: $0.1, owner: nil) }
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
