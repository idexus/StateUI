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
}

extension InsetScroller {
    /// Sets the safe area imposed by the enclosing page.
    public func keepClear(_ clearance: Clearance) {
        takeLeaving()
        scrollClearances.page = clearance
        applyClearance(scrollClearances.combined)
    }

    /// Sets every contribution at once - the page's and each local inset's, by its mount - and applies their sum once:
    /// one geometry, one clearance, never a sum on its way.
    /// Design: docs/design/host/layout.md#the-contents-room
    public func keepClear(page: Clearance, local: [UInt64: Clearance]) {
        takeLeaving()
        scrollClearances.page = page
        scrollClearances.local = local.filter { $0.value != .none }
        scrollClearances.followers = scrollClearances.followers.filter { scrollClearances.local[$0.key] != nil }
        applyClearance(scrollClearances.combined)
    }

    /// Tells local inset edges when their scroller moves or its content extent changes.
    public func localEdgesChanged() {
        for key in scrollClearances.followers.keys.sorted() { scrollClearances.followers[key]?() }
    }

    /// The parts given at once - each contributor's by its mount, `.none` letting one go - and their sum applied once:
    /// a part passing from one contributor to another is never counted twice on its way, nor dropped.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func keepLocal(_ parts: [(mount: UInt64, clearance: Clearance)]) {
        takeLeaving()
        for (mount, clearance) in parts {
            scrollClearances.followers[mount] = nil
            if clearance == .none { scrollClearances.local.removeValue(forKey: mount) }
            else { scrollClearances.local[mount] = clearance }
        }
        applyClearance(scrollClearances.combined)
    }

    /// Has the part `mount` contributed go with the scroller's next update: its contributor left, and another may take
    /// it on in that update; `letGoOfLeaving` lets it go at once where none will.
    func letGoInNextUpdate(_ mount: UInt64) {
        scrollClearances.leaving.insert(mount)
    }

    /// Lets go at once of every part left to go with the next update.
    func letGoOfLeaving() {
        guard !scrollClearances.leaving.isEmpty else { return }
        takeLeaving()
        applyClearance(scrollClearances.combined)
    }

    /// Takes away the parts left to go, for the update under way to apply.
    private func takeLeaving() {
        for mount in scrollClearances.leaving {
            scrollClearances.local.removeValue(forKey: mount)
            scrollClearances.followers[mount] = nil
        }
        scrollClearances.leaving = []
    }

    /// The part contributed by a particular inset layout.
    func keepLocal(_ clearance: Clearance, by mount: UInt64, follow: (@MainActor () -> Void)? = nil) {
        takeLeaving()
        scrollClearances.followers[mount] = follow
        if clearance == .none { scrollClearances.local.removeValue(forKey: mount) }
        else { scrollClearances.local[mount] = clearance }
        applyClearance(scrollClearances.combined)
    }
}

/// The safe-area clearances belonging to one scroller, retained independently by contributor.
@_spi(Host) public struct ScrollClearances {
    var followers: [UInt64: @MainActor () -> Void] = [:]
    var page = Clearance.none
    var local: [UInt64: Clearance] = [:]
    /// The contributors whose parts go with the next update.
    var leaving: Set<UInt64> = []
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
