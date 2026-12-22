// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A scroller keeping clear both the page's bars and each local inset it stands under.
@_spi(Host) @MainActor public protocol InsetScroller: AnyObject {
    /// Where the content stands, measured from its first row clear of the bars.
    var standing: (offset: Point, reach: Point) { get }
    /// The contributions to the inset its native view shows.
    var scrollClearances: ScrollClearances { get set }
    /// Applies their sum to the platform's content and scroll indicators.
    func applyClearance(_ value: Clearance)
    /// Says whether the room keeps its own part on this scroller - none while a chain at its content keeps the whole
    /// clearance - for a scroller whose room's part stands apart from its numbers, to apply with the next sum.
    func roomKeepsItsPart(_ keeps: Bool)
}

extension InsetScroller {
    /// A scroller whose room's part is in its numbers has nothing more to do.
    public func roomKeepsItsPart(_ keeps: Bool) {}

    /// Sets the safe area imposed by the enclosing page.
    public func keepClear(_ clearance: Clearance) {
        scrollClearances.page = clearance
        applyClearance(scrollClearances.combined)
    }

    /// Sets every contribution at once - the page's and each local inset's, by its mount - and applies their sum once:
    /// one geometry, one clearance, never a sum on its way.
    /// Design: docs/design/host/layout.md#the-contents-room
    public func keepClear(page: Clearance, local: [UInt64: Clearance]) {
        scrollClearances.page = page
        scrollClearances.local = local.filter { $0.value != .none }
        scrollClearances.followers = scrollClearances.followers.filter { scrollClearances.local[$0.key] != nil }
        applyClearance(scrollClearances.combined)
    }

    /// Tells local inset edges when their scroller moves or its content extent changes, and its own edges after them.
    public func localEdgesChanged() {
        for key in scrollClearances.followers.keys.sorted() { scrollClearances.followers[key]?() }
        scrollClearances.edgesFollower?()
    }

    /// Sets the page's part and `part` as `mount`'s at once, and applies their sum once - the room keeping its own
    /// part or not (`roomKeeps`) in the same update: a room's chain taking the whole clearance on from the page.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    func keepClear(page: Clearance, part: Clearance, by mount: UInt64, roomKeeps: Bool) {
        roomKeepsItsPart(roomKeeps)
        scrollClearances.page = page
        scrollClearances.followers[mount] = nil
        if part == .none { scrollClearances.local.removeValue(forKey: mount) } else { scrollClearances.local[mount] = part }
        applyClearance(scrollClearances.combined)
    }

    /// The part contributed by a particular inset layout.
    func keepLocal(_ clearance: Clearance, by mount: UInt64, follow: (@MainActor () -> Void)? = nil) {
        scrollClearances.followers[mount] = follow
        if clearance == .none { scrollClearances.local.removeValue(forKey: mount) }
        else { scrollClearances.local[mount] = clearance }
        applyClearance(scrollClearances.combined)
    }
}

/// The safe-area clearances belonging to one scroller, retained independently by contributor.
@_spi(Host) public struct ScrollClearances {
    var followers: [UInt64: @MainActor () -> Void] = [:]
    /// What the scroller's edges follow it by, whatever it keeps clear: an edge beside it keeps nothing clear.
    var edgesFollower: (@MainActor () -> Void)?
    var page = Clearance.none
    var local: [UInt64: Clearance] = [:]
    /// A scroller with no insets.
    public init() {}

    var combined: Clearance {
        local.keys.sorted().reduce(into: page) { sum, key in
            guard let part = local[key] else { return }
            sum.top += part.top
            sum.bottom += part.bottom
            sum.left += part.left
            sum.right += part.right
        }
    }
}
