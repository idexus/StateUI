// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a scroller keeps clear on each edge of its room, in its toolkit's terms: the depth of the bars it reaches
/// under there.
@_spi(Host) public struct Clearance: Equatable, Sendable {
    /// The depth kept clear at the top.
    public var top: Double
    /// The depth kept clear at the left.
    public var left: Double
    /// The depth kept clear at the bottom.
    public var bottom: Double
    /// The depth kept clear at the right.
    public var right: Double

    /// A clearance of these depths.
    public init(top: Double, left: Double, bottom: Double, right: Double) {
        (self.top, self.left, self.bottom, self.right) = (top, left, bottom, right)
    }

    /// Nothing kept clear.
    public static let none = Clearance(top: 0, left: 0, bottom: 0, right: 0)

    /// What a bar standing beside a page at its top takes of what stands over the room - the top, under which it
    /// reaches, its own content clear of it and of the sides - and what it leaves the page below it.
    public var underABarAtTheTop: (bar: Clearance, page: Clearance) {
        (Clearance(top: top, left: left, bottom: 0, right: right), Clearance(top: 0, left: left, bottom: bottom, right: right))
    }

    /// What a bar standing beside a page at its bottom - a row of tabs - takes, and what it leaves the page above it.
    public var overABarAtTheBottom: (bar: Clearance, page: Clearance) {
        (Clearance(top: 0, left: left, bottom: bottom, right: right), Clearance(top: top, left: left, bottom: 0, right: right))
    }
}

/// Where a page's content stands against the safe area of the room it stands in - a window, a sheet, a popover - the
/// same on every host: clear of what stands over the room - the platform's bars, a notch, the keyboard, a popover's
/// arrow, the arrangement's own bars - but on an edge its layout ignores the safe area on, out to the room's edge.
/// Design: docs/design/host/layout.md#the-safe-area
@_spi(Host) public enum SafeAreaArithmetic {
    /// The room a page's content stands in: `safe` - the room clear of what stands over it - reaching out to `whole`
    /// on each edge the content ignores the safe area on, `edges`, and `safe` on the others. The start and the end
    /// are the content's `direction`'s: right to left, the start is the right edge.
    public static func room(safe: Rect, whole: Rect, edges: SafeAreaEdges, direction: LayoutDirection) -> Rect {
        let under = under(edges, direction: direction)
        let minX = under.left ? whole.x : safe.x
        let minY = under.top ? whole.y : safe.y
        let maxX = under.right ? whole.x + whole.width : safe.x + safe.width
        let maxY = under.bottom ? whole.y + whole.height : safe.y + safe.height
        return Rect(x: minX, y: minY, width: max(0, maxX - minX), height: max(0, maxY - minY))
    }

    /// What stands over a room's foot: the keyboard while it is the higher, else the system's bar or home indicator -
    /// never both, the keyboard standing over them.
    public static func bottom(system: Double, keyboard: Double) -> Double {
        max(system, keyboard)
    }

    /// On which edges content ignoring the safe area on `edges` runs under what stands over its room: the start and
    /// the end are its `direction`'s.
    public static func under(
        _ edges: SafeAreaEdges, direction: LayoutDirection
    ) -> (top: Bool, left: Bool, bottom: Bool, right: Bool) {
        let (start, end) = (edges.contains(.start), edges.contains(.end))
        let (left, right) = direction == .rightToLeft ? (end, start) : (start, end)
        return (edges.contains(.top), left, edges.contains(.bottom), right)
    }

    /// What a scroller filling a page's `room` keeps clear on each edge: where the room reaches past `safe` - under
    /// the bars there - their depth, so its first and last content scroll out from under them; nothing on an edge the
    /// room stands clear of them.
    public static func clearance(room: Rect, safe: Rect) -> Clearance {
        guard !room.isEmpty else { return .none }
        return Clearance(
            top: min(room.height, max(0, safe.y - room.y)), left: min(room.width, max(0, safe.x - room.x)),
            bottom: min(room.height, max(0, room.y + room.height - (safe.y + safe.height))),
            right: min(room.width, max(0, room.x + room.width - (safe.x + safe.width))))
    }

    /// Where a scroller keeping `clearance` stands, counted from its first content clear of the bars: its toolkit's
    /// offset `native` with the start's clearance added.
    public static func offset(native: Point, clearance: Clearance) -> Point {
        Point(x: native.x + clearance.left, y: native.y + clearance.top)
    }

    /// The toolkit's offset for a scroller keeping `clearance` to stand at `offset`: the start's clearance taken off.
    public static func native(offset: Point, clearance: Clearance) -> Point {
        Point(x: offset.x - clearance.left, y: offset.y - clearance.top)
    }

    /// The padding of a scroller's document keeping `clearance` clear where its toolkit keeps nothing clear itself:
    /// the author's `padding` with each edge's depth added. The start and the end are `direction`'s.
    public static func padding(_ padding: Insets, keeping clearance: Clearance, direction: LayoutDirection) -> Insets {
        let (start, end) = direction == .rightToLeft ? (clearance.right, clearance.left) : (clearance.left, clearance.right)
        return Insets(
            start: padding.start + start, top: padding.top + clearance.top, end: padding.end + end,
            bottom: padding.bottom + clearance.bottom)
    }
}

extension MountedElement {
    /// The edges this layout runs under what stands over its page on, as the tree says; none where it says nothing.
    public var ignoresSafeArea: SafeAreaEdges {
        value(.ignoresSafeArea).flatMap(SafeAreaEdges.init(memberValue:)) ?? []
    }

    /// The edges a room's content runs under the bars on - a page's, a popover's: what its content says, and each
    /// view its content path passes through (`wrappedContent`) up to one standing its content in a room of its own,
    /// each read in the direction of the view saying it and named in this one's - and, once the room's host said its
    /// space, past the first inset of a chain at its content the sides that chain's content runs under; this
    /// element's own and its path's, for no room.
    /// Design: docs/design/host/layout.md#the-content-path
    public var contentIgnoresSafeArea: SafeAreaEdges {
        var edges: SafeAreaEdges = []
        var held = isRoom ? arrangedChildren.first : self
        while let element = held {
            // Each edge on the side its view names it by, said again in this view's direction.
            for edge in [SafeAreaEdges.top, .start, .bottom, .end] where element.ignoresSafeArea.contains(edge) {
                if let side = RoomSide(edge, direction: element.layoutDirection) {
                    edges.formUnion(side.edge(direction: layoutDirection))
                }
            }
            // A chain at a room's content, the room's host giving its space, stands where what it holds runs under:
            // its bands stand by the room's space. Design: docs/design/host/layout.md#a-rooms-chain
            if isRoom, roomSpace != nil, element.type == .safeAreaInset {
                for side in InsetPath(from: element, standardSpacing: 0).under {
                    edges.formUnion(side.edge(direction: layoutDirection))
                }
                break
            }
            held = element.standsContentInItsOwnRoom ? nil : element.wrappedContent
        }
        return edges
    }

    /// The content a view wrapping it stands for - its first child as written, past an anchor; nil for a view
    /// wrapping none. Its other children - an inset's layer, a scope's parking place - are no part of it.
    /// Design: docs/design/host/layout.md#the-content-path
    public var wrappedContent: MountedElement? {
        guard wrapsContent else { return nil }
        return children.first { writingOrder[$0.id] == 0 }?.placed
    }

    /// Whether this view stands its content in a room of its own, applying the edges its content ignores itself: an
    /// inset does; a scope passes them on.
    var standsContentInItsOwnRoom: Bool { type == .safeAreaInset || insetEdge != nil }

    /// The scroller a room's content is, or the one it holds alone, layout in layout - a ScrollView, or an ItemsView,
    /// whose native collection scrolls; nil for none.
    public var pageScroller: MountedElement? {
        scrollerWalk.last.flatMap { $0.isScroller ? $0 : nil }
    }

    /// The room - a page, a popover - that seeks its scroller (`pageScroller`) through this element's children: its
    /// content, or a view down from it each layout on the way holds alone, but for the scroller; nil for any other.
    /// A change in this element's children may change the room's scroller.
    public var roomSeekingScroller: MountedElement? {
        guard !isScroller else { return nil }
        var room = parent
        while let element = room, !element.isRoom { room = element.parent }
        return room.flatMap { room in room.scrollerWalk.contains { $0 === self } ? room : nil }
    }

    /// The views a room's scroller is sought through: its content - or this element, for no room - then the content
    /// each view wrapping one stands for, or the one view a layout holds alone, to a scroller or to a layout holding
    /// more.
    var scrollerWalk: [MountedElement] {
        var walk: [MountedElement] = []
        var held = isRoom ? arrangedChildren.first : self
        while let element = held {
            walk.append(element)
            if element.wrapsContent {
                held = element.wrappedContent
            } else {
                guard !element.isScroller, element.arrangedChildren.count == 1 else { break }
                held = element.arrangedChildren.first
            }
        }
        return walk
    }

    /// Whether this element scrolls: a ScrollView, or an ItemsView, whose native collection scrolls.
    var isScroller: Bool { type == .scrollView || type == .itemsView }
}

extension MountedElement {
    /// Whether this element is a room content stands in against a safe area: a page - a window's, a sheet's - or a
    /// popover.
    var isRoom: Bool { type == .page || type == .popover }
}
