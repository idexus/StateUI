// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a room stands its content by: its scroller, by its mount, and the room its content's edges leave it.
struct ContentStanding: Equatable {
    let scroller: UInt64?
    let room: Rect?
}

extension MountedElement {
    /// The first inset of the chain at this room's content - a page's, a popover's - through the views wrapping it
    /// and anchors; nil for none, and for any other view.
    var roomChainHead: MountedElement? {
        guard isRoom else { return nil }
        var held = arrangedChildren.first
        while let element = held {
            if element.type == .safeAreaInset { return element }
            held = element.standsContentInItsOwnRoom ? nil : element.wrappedContent
        }
        return nil
    }

    /// The views from this room's content to the first inset of the chain at it, that inset last; none for no chain.
    var roomPathToChainHead: [MountedElement] {
        guard isRoom else { return [] }
        var (path, held) = ([MountedElement](), arrangedChildren.first)
        while let element = held {
            path.append(element)
            if element.type == .safeAreaInset { return path }
            held = element.standsContentInItsOwnRoom ? nil : element.wrappedContent
        }
        return []
    }

    /// The room whose content this inset begins the chain of; nil for any other view.
    public var roomStandingIt: MountedElement? {
        var each = parent
        while let element = each {
            if element.isRoom { return element.roomChainHead === self ? element : nil }
            each = element.parent
        }
        return nil
    }

    /// The room this scroller is the scroller of, which says its space; nil for any other view.
    var roomKeepingIt: MountedElement? {
        var each = parent
        while let element = each, !element.isRoom { each = element.parent }
        guard let room = each, room.roomSpace != nil, room.pageScroller === self else { return nil }
        return room
    }

    /// The layout space this room - a page, a popover - stands its content in, in the coordinates of the room its
    /// content is placed in: what its host last said; a chain at its content allocates its bands in it, and a space
    /// standing otherwise lays that chain out again.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    public func standsContent(in space: LayoutSpace) {
        guard isRoom else { return }
        // Its scroller, kept clear next, says its bars' edges; content standing still says them now, and a scroller its
        // host pads itself.
        defer {
            if padsItsScrollerItself { pageScroller?.scrollEdgesTurned() }
            if pageScroller == nil { barEdgesTurned() }
        }
        let turned = space != roomSpace
        roomSpace = space
        contentStands()
        guard turned else { return }
        roomChainHead?.native.layOutAgain()
        // Whoever reads a place from the safe area reads it from elsewhere, its own view moved or not.
        tree?.spaceTurned()
    }

    /// The room stands its content now: a scroller it seeks no more lets the room's part go, one it comes to seek keeps
    /// it, each in one update.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    private func contentStands() {
        let former = contentStood?.scroller.flatMap { tree?.element(mount: $0) }
        let scroller = pageScroller
        contentStood = contentStanding
        guard former !== scroller else { return }
        former?.letGoOfItsRoom()
        scroller?.keepClear(chain: scroller?.native.insetScroller?.scrollClearances.chain)
    }

    private var contentStanding: ContentStanding { ContentStanding(scroller: pageScroller?.mount, room: contentRoom) }

    /// A patch, or a direction, turned a view on this room's content path: where its scroller or the room its edges leave
    /// it is another than it last stood its content by, it lays out again.
    func contentPathTurned() {
        guard isRoom, let contentStood, contentStood != contentStanding else { return }
        native.layOutAgain()
    }

    /// This scroller is its room's no more: what the room had it keep goes, what the chains reaching it take stays.
    private func letGoOfItsRoom() {
        guard lifecycle == .active, let native = native.insetScroller else { return }
        native.roomKeepsItsPart(false)
        native.keepClear(room: .none, chain: native.scrollClearances.chain)
        scrollEdgesTurned()
    }

    /// The room this room's content stands in, by the space its host last said: what stays safe, out to the whole on
    /// each edge its content ignores; nil before any space.
    public var contentRoom: Rect? {
        roomSpace.map {
            SafeAreaArithmetic.room(
                safe: $0.safe, whole: $0.whole, edges: contentIgnoresSafeArea, direction: layoutDirection)
        }
    }

    /// Has the scroller this room's content is, or holds alone, keep the room's own part in one update - its
    /// `ownClearance`, its views measured by `measure`, or none while the chain at its content keeps the whole - a
    /// chain's part no chain reaches any more let go with it: never nothing on the way.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    public func keepsScrollerClear(
        measure: @escaping @MainActor (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) {
        roomMeasure = measure
        guard let scroller = pageScroller, let native = scroller.native.insetScroller else { return barEdgesTurned() }
        if native.scrollClearances.chain != nil, !scroller.reachedByAChain {
            scroller.chainContributions = [:]
            tree?.chainScrollers.removeAll { $0 === scroller }
            return scroller.keepClear(chain: nil)
        }
        scroller.keepClear(chain: native.scrollClearances.chain)
    }

    /// What this room keeps clear of its own on its scroller, by the space its host last said and its content's edges
    /// as they stand: what covers the scroller where it stands in the room its content stands in - the room's
    /// measure placing it - nothing where it shows nothing; none before any space, and none in numbers for a room
    /// whose host keeps its part otherwise (`roomKeepsItsPart`), never having said it keeps it by them.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    var ownClearance: Clearance {
        padsItsScrollerItself ? .none : clearanceByItsSpace
    }

    /// Whether this room's host keeps its own part on its scroller otherwise than in numbers (`roomKeepsItsPart`): it
    /// said its space, never keeping it by its measure.
    var padsItsScrollerItself: Bool { roomMeasure == nil }

    /// What covers this room's scroller of the room's own, whichever way its host keeps it clear: how deep its rows rest.
    var clearanceByItsSpace: Clearance {
        guard let (window, space) = ownWindow else { return .none }
        return SafeAreaArithmetic.clearance(room: window, safe: space.safe)
    }

    /// The surfaces this room's bars stand over its scroller's window, by the space its host last said; none before
    /// any.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    var ownEdges: [RoomSide: [EdgeSurface]] {
        guard let (window, space) = ownWindow else { return [:] }
        return ScrollEdgeSurfaces.over(
            window, standing: ScrollEdgeSurfaces.bars(whole: space.whole, safe: space.safe))
    }

    /// Where this room's scroller stands in the room its content stands in, by the space its host last said - placed
    /// by the room's measure where its host gave one - and that space; nil before any.
    private var ownWindow: (window: Rect, space: LayoutSpace)? {
        guard let space = roomSpace, let room = contentRoom else { return nil }
        guard let measure = roomMeasure, let content = arrangedChildren.first else { return (room, space) }
        let shown = Self.viewport(from: content, at: room, within: space.whole, measure: measure)
        return (shown, space)
    }

    /// Whether a chain at this room's content keeps the whole clearance its scroller keeps, by the space the room's
    /// host gave it - while a chain's part stands there, whichever chain stood it: the room keeps none of its own.
    public var chainKeepsClearance: Bool {
        roomSpace != nil && roomChainHead != nil && pageScroller?.native.insetScroller?.scrollClearances.chain != nil
    }
}
