// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// Where the children of the page's traveling layouts stand, for the host layer's layout motion: read once before
/// the first change a call from the page makes, and again, for each layout arranged - and the layouts read above a
/// change where it arranged any - once the call's changes are all in; then each view drawn where its place stands on
/// the way.
/// Design: docs/design/platforms/web/layout.md#places-that-travel
@MainActor
final class WebPlacements {
    private struct Followed {
        weak var layout: WebLayoutView?
    }

    /// The layouts whose children travel, held weakly.
    private var followed: [ObjectIdentifier: Followed] = [:]

    /// The layouts whose children's places, as they stood before this call's changes, are read, and those layouts
    /// in the order they were read - a changing view's own, then those above it.
    private var read: Set<ObjectIdentifier> = []
    private var readInOrder: [WebLayoutView] = []

    /// The layouts arranged in this call, in their order, and the views whose places moved.
    private var arranged: [WebLayoutView] = []
    private var layingOutAgain: [WebLayoutView] = []
    private var moved: [ObjectIdentifier: WebDOMView] = [:]

    /// Follows `layout`'s children from now on.
    func follow(_ layout: WebLayoutView) {
        followed[ObjectIdentifier(layout)] = Followed(layout: layout)
    }

    /// Reads where the standing children of the followed layouts in `layouts` - a changing view's own and those
    /// above it, nearest first - stand, before this call's first change among them moves any: a change moves its
    /// own layouts' children alone, and a layout read once a call has every one above it read.
    /// Design: docs/design/platforms/web/layout.md#places-that-travel
    func beforeChange(along layouts: [WebLayoutView]) {
        var reading: [WebLayoutView] = []
        for layout in layouts where followed[ObjectIdentifier(layout)] != nil && !layout.isReleased {
            guard read.insert(ObjectIdentifier(layout)).inserted else { break }
            reading.append(layout)
        }
        guard !reading.isEmpty else { return }
        readInOrder += reading

        let standing = reading.flatMap { layout in
            layout.children.filter { $0.placingLayout === layout && $0.traveling == nil && !$0.isReleased }.map { (layout, $0) }
        }
        let places = WebRelay.places(standing.map { ($0.0.childContainer.node, $0.1.node) })
        for ((_, child), place) in zip(standing, places) { child.slot = child.frame(laidOut: place) }
    }

    /// `layout` arranged its children in this call.
    func arrange(_ layout: WebLayoutView) {
        if !arranged.contains(where: { $0 === layout }) { arranged.append(layout) }
    }

    /// `layout` lays its children out again in this call - where it placed them stood otherwise, as a chain's places:
    /// a round of its own once the layouts arranged are placed, and another while one asks it of more.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func layOutAgain(_ layout: WebLayoutView) {
        if !layingOutAgain.contains(where: { $0 === layout }) { layingOutAgain.append(layout) }
    }

    /// `view` was laid out or sized anew: a chain whose band or content holds it stands otherwise - each holder
    /// standing a chain above it stands its children again in this call.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func sizedAnew(_ view: WebDOMView) {
        var each = view.placingLayout
        while let holder = each {
            if holder.placesByChain { layOutAgain(holder) }
            each = holder.placingLayout
        }
    }

    /// `view`'s place moved: it is drawn there once the call is over.
    func moved(_ view: WebDOMView) {
        moved[ObjectIdentifier(view)] = view
    }

    /// The call is over: each layout arranged places its children where the browser laid them out, traveling there
    /// from where they stood, and every view whose place moved is drawn where it stands.
    func settle() {
        defer { (read, readInOrder) = ([], []) }
        // Let go of released layouts where this call read any: not every frame.
        if !read.isEmpty { followed = followed.filter { $0.value.layout?.isReleased == false } }
        // The layouts arranged, and - where a call arranged any, a child come, gone, shown or hidden - those read above
        // the change, as reached by it: the browser stands a change's room at its end at once - a child gone leaves the
        // flow - so it resizes and moves their children, which travel there under each layout's own motion, as a
        // toolkit's layout follows what it holds on every host. A change inside a child arranges none: its box stands.
        let above = arranged.isEmpty ? [] : readInOrder.filter { layout in !arranged.contains { $0 === layout } }
        for layout in above { layout.places.patchArrived() }
        let layouts = (arranged + above).filter { !$0.isReleased }
        arranged = []
        for layout in layouts { sizedAnew(layout) }
        if !layouts.isEmpty { place(layouts) }
        while !layingOutAgain.isEmpty {
            let again = layingOutAgain.filter { !$0.isReleased }
            layingOutAgain = []
            place(again)
        }
        for view in moved.values.sorted(by: { $0.serial < $1.serial }) where !view.isReleased { view.writePlace() }
        moved = [:]
    }

    /// `read` with each of `views`' words standing by themselves.
    private static func withOwnWords<Read>(of views: ArraySlice<WebDOMView>, _ read: () -> Read) -> Read {
        guard let first = views.first else { return read() }
        return first.withOwnWords { withOwnWords(of: views.dropFirst(), read) }
    }

    private func place(_ layouts: [WebLayoutView]) {
        // A custom layout takes its program's run in the room the browser gave it before any child's place is read:
        // each child's first place is the program's. Design: docs/design/host/layout.md#placed-in-the-pass
        // An inset chain's holder stands its children at their places the same way, which they then travel to.
        let asking = layouts.filter { $0.placementInRoom != nil || $0.standsChainInRoom != nil }
        for (layout, room) in zip(asking, WebRelay.places(asking.map { ($0.node, $0.node) })) {
            guard let room else { continue }
            let size = Size(width: room.width, height: room.height)
            if let stand = layout.standsChainInRoom {
                stand(size)
                continue
            }
            guard let run = layout.placementInRoom?(size), !run.places.isEmpty else { continue }
            layout.setPlacement(run)
        }
        let layouts = layouts.filter(\.travels)
        guard !layouts.isEmpty else { return }

        var pairs: [(layout: Int32, child: Int32)] = []
        for layout in layouts {
            pairs.append((layout.node, layout.node))
            for child in layout.children {
                // Where a standing child stood is where its place sets out from.
                if child.traveling == nil { child.traveling = child.slot }
                child.clearSizeOverride()
                pairs.append((layout.childContainer.node, child.node))
            }
        }
        // Each child laid out by itself for the read: its words out of the frame they stand in on the way, which
        // would lay its box out at the frame's width - new words in the frame of the last ones break onto more lines.
        let framed = layouts.flatMap(\.children).filter { $0.wordsFrame != nil }
        var read = Self.withOwnWords(of: framed[...]) { WebRelay.places(pairs) }[...]
        for layout in layouts {
            let room = read.removeFirst()
            layout.places.begin(width: room?.width ?? 0, height: room?.height ?? 0,
                                underHand: (layout as? WebSplitView)?.underHand ?? false)
            for (index, child) in layout.children.enumerated() {
                child.slot = child.frame(laidOut: read.removeFirst())
                moved[ObjectIdentifier(child)] = child
                guard let slot = child.slot else {
                    child.traveling = nil
                    continue
                }
                layout.place(child, at: index, slot: slot)
            }
        }
    }
}
