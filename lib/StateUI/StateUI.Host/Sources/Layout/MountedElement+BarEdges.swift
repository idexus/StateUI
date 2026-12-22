// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// How a room's bar shows the edge of what passes under it - or goes on past it, where the bar stands beside the rows -
/// the same on every host. The bar draws its own ground; an inset touching it draws the rest and the line.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@_spi(Host) public struct BarEdge: Equatable, Sendable {
    /// How it shows; never `.none`, which leaves the bar standing on its page.
    public let treatment: ScrollEdgeTreatment
    /// Whether the edge's one line stands along the bar: no inset further in holds it.
    public let holdsLine: Bool
    /// The color its blur takes its hue from: what its page stands on (`pageHue`); nil for the platform's own.
    public var hue: MemberValue?

    /// The ground a bar standing over `band` at `side` draws: what a host that draws its bars' edges itself draws as an
    /// inset's.
    public func ground(over band: Rect, at side: RoomSide) -> InsetGround {
        InsetGround(side: side, frame: band, treatment: treatment, holdsLine: holdsLine, hue: hue)
    }
}

extension MountedElement {
    /// The edges this room's bars show now, by the side they stand at: a side left out stands bare, and none for any
    /// view but a room.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public var barEdges: [RoomSide: BarEdge] { shownBarEdges ?? [:] }

    /// The edge the window's one bar shows at `side` over this page: none where the bar stands beyond an arrangement's
    /// inset, touching none of the page's rows.
    /// Design: docs/design/host/layout.md#an-arrangements-insets
    public func windowBarEdge(at side: RoomSide) -> BarEdge? {
        standsPastAnArrangementsInset(at: side) ? nil : barEdges[side]
    }

    /// Shows this room's bars' edges again where they turned: the edges its scroller shows, or its content standing
    /// still under them.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func barEdgesTurned() {
        guard isRoom, roomSpace != nil else { return }
        let (content, surfaces) = pageScroller.map { ($0, $0.edgeSurfaces) }
            // Content standing still says its edges from where its path ends, as its insets hear it.
            ?? (InsetPath(from: arrangedChildren.first).content ?? arrangedChildren.first ?? self,
                roomChainHead?.stillSurfaces ?? ownEdges)
        showBarEdges(under: surfaces, content.edges(under: surfaces))
    }

    /// Shows this room's bars what `resolved`, the edges under `surfaces`, make of them, where it turned: what its
    /// scroller worked out as it moved, or its content standing still.
    func showBarEdges(under surfaces: [RoomSide: [EdgeSurface]], _ resolved: [RoomSide: ScrollEdge]) {
        guard isRoom, roomSpace != nil else { return }
        // A popover stands on its platform's own surface.
        let hue = type == .page ? pageHue : nil
        let edges = resolved.reduce(into: [RoomSide: BarEdge]()) { bars, each in
            let (side, edge) = each
            guard edge.treatment != .none, let bar = surfaces[side]?.first(where: { $0.owner == nil })?.reach,
                  let group = edge.boundary.groups.first(where: { $0.outer <= bar.outer && bar.inner <= $0.inner }),
                  group.covered else { return }
            bars[side] = BarEdge(
                treatment: edge.treatment, holdsLine: group.inner == bar.inner && group.inner == edge.boundary.line,
                hue: hue)
        }
        guard edges != shownBarEdges else { return }
        shownBarEdges = edges
        native.showBarEdges(edges)
    }

    /// The room this view stands in - a page, a popover; nil for none.
    var enclosingRoom: MountedElement? {
        var each = parent
        while let element = each, !element.isRoom { each = element.parent }
        return each
    }
}
