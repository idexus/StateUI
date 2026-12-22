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

    /// The ground a bar standing over `band` at `side` draws, in `hue`: what a host that draws its bars' edges itself
    /// draws as an inset's.
    public func ground(over band: Rect, at side: RoomSide, hue: MemberValue?) -> InsetGround {
        InsetGround(side: side, frame: band, treatment: treatment, holdsLine: holdsLine, hue: hue)
    }
}

extension MountedElement {
    /// The edges this room's bars show now, by the side they stand at: a side left out stands bare, and none for any
    /// view but a room.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public var barEdges: [RoomSide: BarEdge] { shownBarEdges ?? [:] }

    /// Shows this room's bars' edges again where they turned: the edges its scroller shows, or its content standing
    /// still under them.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func barEdgesTurned() {
        guard isRoom, roomSpace != nil else { return }
        let (content, surfaces) = pageScroller.map { ($0, $0.edgeSurfaces) }
            ?? (arrangedChildren.first ?? self, roomChainHead?.stillSurfaces ?? ownEdges)
        let edges = content.edges(under: surfaces).reduce(into: [RoomSide: BarEdge]()) { bars, each in
            let (side, edge) = each
            guard edge.treatment != .none, let bar = surfaces[side]?.first(where: { $0.owner == nil })?.reach,
                  let group = edge.boundary.groups.first(where: { $0.outer <= bar.outer && bar.inner <= $0.inner }),
                  group.covered else { return }
            bars[side] = BarEdge(
                treatment: edge.treatment, holdsLine: group.inner == bar.inner && group.inner == edge.boundary.line)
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
