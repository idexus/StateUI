// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A view a page scrolls by - a ScrollView's, an ItemsView's: it keeps clear what stands over it, and says where it
/// stands.
@_spi(Host) @MainActor public protocol InsetScroller: AnyObject {
    /// Where the content stands and the farthest it stands, measured from its first row clear of the bars.
    var standing: (offset: Point, reach: Point) { get }
    /// What it keeps clear, and for whom.
    var scrollClearances: ScrollClearances { get set }
    /// Applies what it keeps clear to the platform's content and scroll indicators.
    func applyClearance(_ value: Clearance)
    /// Says whether the room keeps its own part on this scroller - none while a chain at its content keeps the whole
    /// clearance - for a scroller whose room's part stands apart from its numbers, to apply with the next sum.
    func roomKeepsItsPart(_ keeps: Bool)
}

extension InsetScroller {
    /// A scroller whose room's part is in its numbers has nothing more to do.
    public func roomKeepsItsPart(_ keeps: Bool) {}

    /// Keeps `clearance` clear for its room, whatever chains keep on it.
    public func keepClear(_ clearance: Clearance) {
        keepClear(room: clearance, chain: scrollClearances.chain)
    }

    /// Keeps clear what its room takes and what the chains reaching it do, nil for no chain, in one update: one
    /// geometry, one clearance, never a sum on its way.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    func keepClear(room: Clearance, chain: Clearance?) {
        (scrollClearances.room, scrollClearances.chain) = (room, chain)
        applyClearance(scrollClearances.combined)
    }

    /// Tells the scroller's edges it moved or its content's extent changed.
    public func scrollEdgesChanged() {
        scrollClearances.edgesFollower?()
    }
}

/// What a scroller keeps clear, each part by whom it is for.
@_spi(Host) public struct ScrollClearances {
    /// What the scroller's edges follow it by, whatever it keeps clear: an edge beside it keeps nothing clear.
    var edgesFollower: (@MainActor () -> Void)?
    /// What its room's bars take.
    var room = Clearance.none
    /// What the chains reaching it take together; nil while none stands its part.
    var chain: Clearance?
    /// A scroller with nothing over it.
    public init() {}

    /// Both parts together, which its host applies.
    var combined: Clearance {
        guard let chain else { return room }
        return Clearance(top: room.top + chain.top, left: room.left + chain.left,
                         bottom: room.bottom + chain.bottom, right: room.right + chain.right)
    }
}
