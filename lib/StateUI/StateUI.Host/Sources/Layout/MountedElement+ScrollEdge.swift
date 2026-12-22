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
