// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// What the edge on `side` of this scroller's room shows as its rows pass the surfaces over it: the word of the
    /// nearest view naming that side - from the scroller up through its page and the arrangement showing it, to the
    /// window, a sheet or a popover, each of which begins anew - else `.automatic`.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public func scrollEdgeTreatment(at side: RoomSide) -> ScrollEdgeTreatment {
        ScrollEdgeDeclaration.said(at: side, owners: scrollEdgeOwners) ?? .automatic
    }

    /// What each edge of this scroller's room shows now, on each side something stands over: the nearest word naming
    /// it and the boundary its rows pass - the surfaces the chains reaching it stand there and its room's bars, from one
    /// origin, its window's edge - its rows resting by what it keeps clear and standing where it scrolled to.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public var scrollEdges: [RoomSide: ScrollEdge] { edges(under: edgeSurfaces) }

    /// The layers of the insets standing over `edge` of this scroller, the outermost first.
    public func insetLayers(over edge: ScrollEdge) -> [MountedElement] {
        edge.layers.compactMap { tree?.element(mount: $0) }
    }

    /// The surfaces over each edge of this scroller's window, the outermost first: the bands of the chains reaching
    /// it, and its room's bars - which a room's chain gives with its bands.
    var edgeSurfaces: [RoomSide: [EdgeSurface]] {
        let room = roomKeepingIt
        var surfaces = room?.chainKeepsClearance == true ? [:] : room?.ownEdges ?? [:]
        if !chainContributions.isEmpty {
            // The heads are views above the scroller: of two at one depth the outer leads, whichever was made first.
            var heads: [ChainContribution] = []
            for head in sequence(first: self, next: \.parent).dropFirst() {
                if let part = chainContributions[head.mount], part.head.object === head, head.reaches(self) {
                    heads.append(part)
                }
            }
            for part in heads.reversed() { surfaces.merge(part.edges) { $0 + $1 } }
        }
        return surfaces.mapValues(ScrollEdgeSurfaces.outermostFirst)
    }

    /// How deep this scroller's rows rest on each side: what it keeps clear, its room's own part among it where its host
    /// pads it itself; none for a view that scrolls not at all.
    private var restingClearance: Clearance {
        guard let parts = native.insetScroller?.scrollClearances else { return .none }
        let kept = parts.combined
        guard let room = roomKeepingIt, !room.chainKeepsClearance, room.padsItsScrollerItself else { return kept }
        let own = room.clearanceByItsSpace
        return Clearance(top: kept.top + own.top, left: kept.left + own.left, bottom: kept.bottom + own.bottom,
                         right: kept.right + own.right)
    }

    /// What each edge under `surfaces` shows, as this view's rows stand against them - one that scrolls not at all
    /// stands under every surface reaching over it.
    func edges(under surfaces: [RoomSide: [EdgeSurface]]) -> [RoomSide: ScrollEdge] {
        let scroller = native.insetScroller
        let (standing, kept) = (scroller?.standing, restingClearance)
        return surfaces.reduce(into: [:]) { edges, over in
            let (side, surfaces) = over
            let boundary = ScrollBoundary(
                surfaces: surfaces.map(\.reach), resting: kept.depth(on: side),
                scrolled: standing.map { ScrollBoundary.scrolled(at: side, offset: $0.offset, reach: $0.reach) },
                runsUnder: surfaces.contains { $0.reach.inner > ScrollBoundary.touching })
            edges[side] = ScrollEdge(
                treatment: scrollEdgeTreatment(at: side), boundary: boundary, layers: surfaces.compactMap(\.owner))
        }
    }

    /// Shows this scroller's edges again where they turned - its surfaces, what it keeps clear, where it scrolled to, a
    /// word on them - and follows its scrolling from now on, whatever it keeps clear.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func scrollEdgesTurned() {
        guard let scroller = native.insetScroller else { return }
        if scroller.scrollClearances.edgesFollower == nil {
            scroller.scrollClearances.edgesFollower = { [weak self] in self?.scrollEdgesTurned() }
        }
        let surfaces = edgeSurfaces
        let edges = self.edges(under: surfaces)
        if edges != shownScrollEdges, lifecycle == .active {
            shownScrollEdges = edges
            native.showScrollEdges(edges)
        }
        showGrounds(under: surfaces, edges)
        roomKeepingIt?.showBarEdges(under: surfaces, edges)
    }

    /// Shows the grounds of the chain this inset begins again where they turned, over content that scrolls not at all.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func stillEdgesTurned() {
        defer { roomStandingIt?.barEdgesTurned() }
        guard let stillSurfaces, let content = InsetPath(from: self).content else {
            return showGrounds(under: [:], [:])
        }
        showGrounds(under: stillSurfaces, content.edges(under: stillSurfaces))
    }

    /// Has each inset layer among `surfaces` show the ground it draws as `edges` stand, and each one that showed one
    /// here and draws none now show none.
    private func showGrounds(under surfaces: [RoomSide: [EdgeSurface]], _ edges: [RoomSide: ScrollEdge]) {
        var grounds: [UInt64: InsetGround] = [:]
        // The room it stands in says it: a popover stands on its platform's own surface.
        let room = edges.isEmpty ? nil : enclosingRoom
        let hue = room?.type == .page ? room?.pageHue : nil
        for (side, edge) in edges {
            grounds.merge(ScrollEdgeSurfaces.grounds(of: surfaces[side] ?? [], at: side, under: edge, hue: hue)) { $1 }
        }
        for mount in groundedLayers.union(grounds.keys).sorted() {
            // A layer leaving is drawn as it stood, its ground with it.
            guard let layer = tree?.element(mount: mount), layer.lifecycle == .active else { continue }
            if grounds[mount] != nil {
                layer.groundOwner = self.mount
            } else {
                guard layer.groundOwner == self.mount else { continue }
                layer.groundOwner = nil
            }
            guard layer.shownGround != grounds[mount] else { continue }
            layer.shownGround = grounds[mount]
            layer.native.showGround(grounds[mount])
        }
        groundedLayers = Set(grounds.keys)
    }

    /// This view is drawn no more: the edges it had its toolkit hang on the insets over it go with it, and the grounds it
    /// had them show, where no other has claimed them since.
    func letGoOfItsEdges() {
        if shownScrollEdges != nil {
            shownScrollEdges = nil
            native.showScrollEdges([:])
        }
        if !groundedLayers.isEmpty { showGrounds(under: [:], [:]) }
    }

    /// A word on scroll edges this view holds turned: each scroller under it, and each chain over still content here,
    /// shows its edges again.
    func scrollEdgeWordsTurned() {
        turnScrollEdgesHeld()
        // The bars of the page around them show the word too.
        enclosingRoom?.barEdgesTurned()
        if let head = insetChainHead, head !== self, head.stillSurfaces != nil { head.stillEdgesTurned() }
    }

    /// What this page, arrangement or window stands on turned, the hue its insets' grounds take: they show again.
    func pageGroundTurned() {
        guard type == .page || type == .window || isArrangement else { return }
        turnScrollEdgesHeld()
    }

    private func turnScrollEdgesHeld() {
        if shownScrollEdges != nil { scrollEdgesTurned() }
        if stillSurfaces != nil { stillEdgesTurned() }
        barEdgesTurned()
        // What an arrangement holds apart from its pages too: a sheet stands on its ground.
        for child in held { child.turnScrollEdgesHeld() }
    }

    /// The words on scroll edges this view holds, by their mounts - an arrangement's apart from its pages.
    var scrollEdgeWords: [UInt64] { held.filter { $0.type == ScrollEdgeContract.nodeType }.map(\.mount) }

    /// The views with a word on this scroller's edges, the nearest first, each one's words in the order written, each
    /// word's start and end as its view lays out.
    var scrollEdgeOwners: [[ScrollEdgeDeclaration]] {
        var (owners, each): ([[ScrollEdgeDeclaration]], MountedElement?) = ([], self)
        while let element = each {
            let words = element.held.filter { $0.type == ScrollEdgeContract.nodeType && $0.lifecycle == .active }
                .compactMap { word -> ScrollEdgeDeclaration? in
                    guard let edges = word.value(ScrollEdgeContract.edges.token).flatMap(SafeAreaEdges.init(memberValue:))
                    else { return nil }
                    let treatment = word.value(ScrollEdgeContract.treatment.token)
                        .flatMap(ScrollEdgeTreatment.init(memberValue:)) ?? .automatic
                    return ScrollEdgeDeclaration(edges: edges, treatment: treatment, direction: element.layoutDirection)
                }
            if !words.isEmpty { owners.append(words) }
            if Self.beginsScrollEdgesAnew.contains(element.type) { break }
            each = element.parent
        }
        return owners
    }

    /// The rooms that begin their scrollers' edges anew: nothing above them says them.
    private static let beginsScrollEdgesAnew: Set<NodeType> = [.window, .sheet, .popover]
}
