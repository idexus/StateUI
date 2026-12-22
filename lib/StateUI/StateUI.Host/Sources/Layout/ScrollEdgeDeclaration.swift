// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A view's word on how rows passing some edges of its room show, its start and end as it lays out; the edge on a
/// side shows what the nearest view naming it says, the same on every host.
/// Design: docs/design/host/layout.md#a-scrolling-boundary
@_spi(Host) public struct ScrollEdgeDeclaration: Equatable, Sendable {
    /// The edges it names.
    public var edges: SafeAreaEdges
    /// How rows passing them show.
    public var treatment: ScrollEdgeTreatment
    /// The direction its view lays out in, which says where its start and end stand.
    public var direction: LayoutDirection

    /// A declaration of `treatment` at `edges`, laid out in `direction`.
    public init(edges: SafeAreaEdges, treatment: ScrollEdgeTreatment, direction: LayoutDirection) {
        (self.edges, self.treatment, self.direction) = (edges, treatment, direction)
    }

    /// Whether it names the edge on `side`.
    public func names(_ side: RoomSide) -> Bool {
        Self.each.contains { edges.contains($0) && RoomSide($0, direction: direction) == side }
    }

    /// What the edge on `side` shows: the nearest owner's word naming it - the last one it wrote naming it - else
    /// `.automatic`. `owners` stand nearest first, each one's declarations in the order written; an owner saying
    /// `.automatic` says it, so nothing further out counts.
    public static func treatment(at side: RoomSide, owners: [[ScrollEdgeDeclaration]]) -> ScrollEdgeTreatment {
        said(at: side, owners: owners) ?? .automatic
    }

    /// What `owners` say of the edge on `side`, as `treatment(at:owners:)` finds it; nil where none names it.
    static func said(at side: RoomSide, owners: [[ScrollEdgeDeclaration]]) -> ScrollEdgeTreatment? {
        owners.lazy.compactMap { owner in owner.last { $0.names(side) }?.treatment }.first
    }

    /// Each edge alone.
    private static let each: [SafeAreaEdges] = [.start, .top, .end, .bottom]
}
