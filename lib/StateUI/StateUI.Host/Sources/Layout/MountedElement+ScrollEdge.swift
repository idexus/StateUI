// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// What the edge on `side` of this scroller's room shows as its rows pass the surfaces over it: the word of the
    /// nearest view naming that side - from the scroller up through its page and the arrangement showing it, to the
    /// window, a sheet or a popover, each of which begins anew - else what the page it is the scroller of has its bar
    /// there show, else `.automatic`.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public func scrollEdgeTreatment(at side: RoomSide) -> ScrollEdgeTreatment {
        if let said = ScrollEdgeDeclaration.said(at: side, owners: scrollEdgeOwners) { return said }
        guard let page = enclosing(type: .page), page.pageScroller === self else { return .automatic }
        return switch side {
        case .top: page.barScrollEdge
        case .bottom: page.chromeBottomViewEdge
        case .left, .right: .automatic
        }
    }

    /// What the views around this page's scroller - around its content, where it scrolls not at all - say of the edge
    /// its bar at `side` shows; nil where none names it.
    func barEdgeSaid(at side: RoomSide) -> ScrollEdgeTreatment? {
        let page = visiblePage ?? self
        guard let held = page.pageScroller ?? page.arrangedChildren.first else { return nil }
        return ScrollEdgeDeclaration.said(at: side, owners: held.scrollEdgeOwners)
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
    private var edgeSurfaces: [RoomSide: [EdgeSurface]] {
        var surfaces = chainPartStands ? [:] : roomKeepingIt?.ownEdges ?? [:]
        for key in chainContributions.keys.sorted() {
            guard let each = chainContributions[key], each.head.object?.reaches(self) == true else { continue }
            surfaces.merge(each.edges) { $0 + $1 }
        }
        return surfaces.mapValues(ScrollEdgeSurfaces.outermostFirst)
    }

    /// What each edge under `surfaces` shows, as this view's rows stand against them - one that scrolls not at all
    /// stands under every surface reaching over it.
    private func edges(under surfaces: [RoomSide: [EdgeSurface]]) -> [RoomSide: ScrollEdge] {
        let scroller = native.insetScroller
        let (standing, kept) = (scroller?.standing, scroller?.scrollClearances.combined ?? .none)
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
        if edges != shownScrollEdges {
            shownScrollEdges = edges
            native.showScrollEdges(edges)
        }
        showGrounds(under: surfaces, edges)
    }

    /// Shows the grounds of the chain this inset begins again where they turned, over content that scrolls not at all.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func stillEdgesTurned() {
        guard let stillSurfaces, let content = InsetPath(from: self, standardSpacing: 0).content else {
            return showGrounds(under: [:], [:])
        }
        showGrounds(under: stillSurfaces, content.edges(under: stillSurfaces))
    }

    /// Has each inset layer among `surfaces` show the ground it draws as `edges` stand, and each one that showed one
    /// here and draws none now show none.
    private func showGrounds(under surfaces: [RoomSide: [EdgeSurface]], _ edges: [RoomSide: ScrollEdge]) {
        var grounds: [UInt64: InsetGround] = [:]
        let hue = edges.isEmpty ? nil : enclosing(type: .page)?.bottomViewTint
        for (side, edge) in edges {
            grounds.merge(ScrollEdgeSurfaces.grounds(of: surfaces[side] ?? [], at: side, under: edge, hue: hue)) { $1 }
        }
        for mount in groundedLayers.union(grounds.keys).sorted() {
            guard let layer = tree?.element(mount: mount), layer.shownGround != grounds[mount] else { continue }
            layer.shownGround = grounds[mount]
            layer.native.showGround(grounds[mount])
        }
        groundedLayers = Set(grounds.keys)
    }

    /// A word on scroll edges this view holds turned: each scroller under it, and each chain over still content here,
    /// shows its edges again.
    func scrollEdgeWordsTurned() {
        turnScrollEdgesHeld()
        // The bars of the page shown over them show the word too.
        if standsOnAPagesPath { tree?.chromeTouched = true }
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
        for child in children { child.turnScrollEdgesHeld() }
    }

    /// The words on scroll edges this view holds, by their mounts.
    var scrollEdgeWords: [UInt64] { children.filter { $0.type == ScrollEdgeContract.nodeType }.map(\.mount) }

    /// The views with a word on this scroller's edges, the nearest first, each one's words in the order written, each
    /// word's start and end as its view lays out.
    var scrollEdgeOwners: [[ScrollEdgeDeclaration]] {
        var (owners, each): ([[ScrollEdgeDeclaration]], MountedElement?) = ([], self)
        while let element = each {
            let words = element.children.filter { $0.type == ScrollEdgeContract.nodeType && $0.lifecycle == .active }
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
