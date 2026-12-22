// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// What the edge on `side` of this scroller's room shows as its rows pass the surfaces over it: the word of the
    /// nearest view naming that side - from the scroller up through its page and the arrangement showing it, to the
    /// window, a sheet or a popover, each of which begins anew - else `.automatic`.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public func scrollEdgeTreatment(at side: RoomSide) -> ScrollEdgeTreatment {
        ScrollEdgeDeclaration.treatment(at: side, owners: scrollEdgeOwners)
    }

    /// What each edge of this scroller's room shows now, on each side something stands over: the nearest word naming
    /// it and the boundary its rows pass - the surfaces the chains reaching it stand there and its room's bars, from one
    /// origin, its window's edge - its rows resting by what it keeps clear and standing where it scrolled to.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    public var scrollEdges: [RoomSide: ScrollEdge] {
        guard let scroller = native.insetScroller else { return [:] }
        var (surfaces, under): ([RoomSide: [ScrollBoundary.Surface]], Set<RoomSide>) = ([:], [])
        for key in chainContributions.keys.sorted() {
            guard let each = chainContributions[key], each.head.object?.reaches(self) == true else { continue }
            for (side, list) in each.edges { surfaces[side, default: []] += list }
            under.formUnion(each.under)
        }
        if !chainPartStands, let own = roomKeepingIt?.ownEdges {
            for (side, list) in own.surfaces { surfaces[side, default: []] += list }
            under.formUnion(own.under)
        }
        let (standing, kept) = (scroller.standing, scroller.scrollClearances.combined)
        var edges: [RoomSide: ScrollEdge] = [:]
        for (side, list) in surfaces where !list.isEmpty {
            let boundary = ScrollBoundary(
                surfaces: list.sorted { ($0.outer, $0.inner) < ($1.outer, $1.inner) }, resting: kept.depth(on: side),
                scrolled: ScrollBoundary.scrolled(at: side, offset: standing.offset, reach: standing.reach),
                runsUnder: under.contains(side))
            edges[side] = ScrollEdge(treatment: scrollEdgeTreatment(at: side), boundary: boundary)
        }
        return edges
    }

    /// Shows this scroller's edges again where they turned - its surfaces, what it keeps clear, where it scrolled to, a
    /// word on them - and follows its scrolling from now on, whatever it keeps clear.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func scrollEdgesTurned() {
        guard let scroller = native.insetScroller else { return }
        if scroller.scrollClearances.edgesFollower == nil {
            scroller.scrollClearances.edgesFollower = { [weak self] in self?.scrollEdgesTurned() }
        }
        let edges = scrollEdges
        guard edges != shownScrollEdges else { return }
        shownScrollEdges = edges
        native.showScrollEdges(edges)
    }

    /// A word on scroll edges this view holds turned: each scroller under it showing edges shows them again.
    func scrollEdgeWordsTurned() {
        func turn(_ element: MountedElement) {
            if element.shownScrollEdges != nil { element.scrollEdgesTurned() }
            element.children.forEach(turn)
        }
        turn(self)
    }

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
