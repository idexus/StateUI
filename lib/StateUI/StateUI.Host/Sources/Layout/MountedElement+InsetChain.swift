// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

extension MountedElement {
    /// Whether this inset begins its chain: no inset above it holds it as its content, through scopes and anchors.
    public var beginsInsetChain: Bool {
        guard type == .safeAreaInset else { return false }
        var (child, each) = (self, parent)
        while let element = each, element.forwardsContent(to: child) {
            if element.type == .safeAreaInset { return false }
            (child, each) = (element, element.parent)
        }
        return true
    }

    /// The size the chain beginning at this inset asks in a proposal of `width` and `height` - nil where a side is
    /// unbounded: every band measured (`measure`) in what the bands outside it leave across its side, the content in
    /// what they all leave but on the sides it runs under. Nil for any other view.
    public func insetChainSize(
        width: Double?, height: Double?,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Size? {
        guard type == .safeAreaInset else { return nil }
        let path = InsetPath(from: self)
        return SafeAreaInsetArithmetic.size(
            path.bands, proposal: (width, height),
            runsUnder: (path.under.contains(.top), path.under.contains(.left), path.under.contains(.bottom),
                        path.under.contains(.right)),
            band: { index, width, height in path.insets[index].insetLayer.map { measure($0, width, height) } ?? .zero },
            content: { width, height in
                // The content asks its own size, its margins with it, and nothing hidden: the single-child arithmetic.
                withoutActuallyEscaping(measure) { measure in
                    let child = path.content.map { content in
                        MeasuredChild(values: content.layoutValues, isShown: content.bool(.isVisible) != false) {
                            measure(content, $0, $1)
                        }
                    }
                    return SingleChildArithmetic.size(of: child, width: width, height: height)
                }
            })
    }

    /// The size a host writes on the view of an inset beginning a chain where its toolkit takes the size as written -
    /// the Web: as wide as the chain asks by itself, as tall as it asks in `width` - its holder's room as it places,
    /// else the width the view was last laid out to; nil for any other view.
    /// Design: docs/design/host/layout.md#a-size-written-on-the-view
    public func writtenInsetChainSize(
        fittedTo width: Double? = nil,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Size? {
        guard beginsInsetChain,
              let natural = insetChainSize(width: nil, height: nil, measure: measure)
        else { return nil }
        let fitted = (width ?? laidOutRoom?.width).flatMap {
            insetChainSize(width: $0, height: nil, measure: measure)
        }
        return Size(width: natural.width, height: fitted?.height ?? natural.height)
    }

    /// The first inset of the chain whose path this view - an inset, a scope, an anchor - stands on: itself, beginning
    /// one; nil for a view on no chain's path, and for the content at a chain's end.
    public var insetChainHead: MountedElement? {
        guard type == .safeAreaInset || type == .anchor || wrapsContent else { return nil }
        return insetChainReaching
    }

    /// The first inset of the chain whose path reaches this view - a view on it, or the content at its end; nil for
    /// any other: what turns the room this view lays out turns that chain.
    var insetChainReaching: MountedElement? {
        var head: MountedElement? = type == .safeAreaInset ? self : nil
        var (child, each) = (self, parent)
        while let element = each, element.forwardsContent(to: child) {
            if element.type == .safeAreaInset { head = element }
            (child, each) = (element, element.parent)
        }
        return head
    }

    /// An edge this view - a room's content, a chain's, or a view on the path to either - ignores turned: the room
    /// places its content again; the chain's first inset lays out again, and the content and its rows arrive at their
    /// next places with the depth its scroller keeps clear, so the first row stands where it stood.
    /// Design: docs/design/host/motion.md#a-room-the-safe-area-turned
    func ignoredEdgeTurned() {
        roomOfContent?.native.layOutAgain()
        guard let head = insetChainReaching else { return }
        head.native.layOutAgain()
        // Only where the content runs under other sides something stands on than as it was placed: an edge nothing
        // covers, one a view on the path ignored already, or a turn back before the placement moves nothing.
        let path = InsetPath(from: head)
        guard let content = path.content, let stood = head.chainStood else { return }
        tree?.travelingLayouts.underlapTurned(content, turned: path.under.intersection(stood.covered) != stood.under)
    }

    /// This view, one an inset shows, came to show or went: the inset's band opened or closed, though nothing's own size
    /// turned - the view fades where it stands - so what stands by the band lays out again: the chain from its first
    /// inset, or the arrangement the inset stands around - whose bars the window's chrome follows (true): what they stand
    /// under turned too.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func insetBandTurned() -> Bool {
        var layer = parent
        while let each = layer, each.type == .anchor { layer = each.parent }
        guard let layer, let inset = layer.parent, inset.insetLayer === layer else { return false }
        if let arrangement = inset.parent, arrangement.isArrangement {
            arrangement.native.layOutAgain()
            for page in arrangement.children.flatMap(\.pages) { page.native.showBarEdges(page.barEdges) }
            return true
        }
        inset.insetChainReaching?.native.layOutAgain()
        return false
    }

    /// The room - a page, a popover - whose content this view is, or stands for on its content path; nil for any other:
    /// it places its content by the edges it ignores.
    var roomOfContent: MountedElement? {
        var (child, each) = (self, parent)
        while let element = each {
            if element.isRoom { return element.arrangedChildren.first === child ? element : nil }
            guard element.forwardsContent(to: child) else { return nil }
            (child, each) = (element, element.parent)
        }
        return nil
    }

    /// The child this view arranges for the layout item `mount` - past an anchor, as `arrangedChildren` stands it.
    public func arrangedChild(mount: UInt64) -> MountedElement? {
        arrangedChildren.first { $0.mount == mount }
    }

    /// The chain places this view's holder stands its children by in `bounds`: those of the chain whose path it
    /// stands on, worked out from that chain's first inset in the same room - every view on a path stands in its
    /// first inset's whole room - and, the chain at a room's content, in the room's layout space; nil off any
    /// chain's path.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    public func insetChainToPlaceChildren(
        in bounds: Rect, measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetChainPlaces? {
        guard let head = insetChainHead else { return nil }
        // The room's space as the first inset stands in it: in the room the room stands its content in, each view on
        // the way to the first inset placed as its holder places it - a scope by its area and alignment as a ZStack.
        let space = head.roomStandingIt.flatMap { room in
            room.roomSpace.map { space -> LayoutSpace in
                var frame = room.contentRoom ?? space.safe
                for element in room.roomPathToChainHead {
                    let holder = element.placingParent
                    if let holder, holder !== room,
                       let placed = Self.place(element, by: holder, in: frame, measure: measure) {
                        frame = placed
                        continue
                    }
                    frame = withoutActuallyEscaping(measure) { measure in
                        SingleChildArithmetic.place(
                            of: MeasuredChild(values: element.layoutValues, isShown: true) { measure(element, $0, $1) },
                            in: frame, direction: holder?.layoutDirection ?? room.layoutDirection)
                    }
                }
                // What of the bars covers the first inset there, as deep on each side at the size its holder lays it
                // out at - a sidebar's resting width measured while it slides.
                let local = space.localized(to: frame)
                // Each rectangle as far from each edge of the bounds as from the frame's: one laid out at another size
                // than the room's now - a sidebar's resting width - keeps what covers it on each side.
                let onBounds = { (rect: Rect) -> Rect in
                    let (right, bottom) = (frame.width - rect.x - rect.width, frame.height - rect.y - rect.height)
                    return Rect(x: rect.x, y: rect.y, width: max(0, bounds.width - rect.x - right),
                                height: max(0, bounds.height - rect.y - bottom))
                }
                return LayoutSpace(
                    whole: onBounds(local.whole), safe: onBounds(local.safe), ground: onBounds(local.ground))
            }
        }
        return head.insetChainPlaces(in: bounds, space: space, measure: measure)
    }

    /// Where the views of the chain beginning at this inset stand in `bounds`, handed `space` - the bounds alone, for
    /// none: every band allocated once, each layer measured (`measure`) across its side. Nil for any other view.
    public func insetChainPlaces(
        in bounds: Rect, space: LayoutSpace?,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetChainPlaces? {
        guard type == .safeAreaInset else { return nil }
        let isRooms = space != nil
        let space = space ?? LayoutSpace(whole: bounds, safe: bounds, ground: bounds)
        let path = InsetPath(from: self)
        return insetPlaces(in: bounds, space: space, room: isRooms, path: path, measure: measure)
    }

    func insetPlacement(
        _ path: InsetPath, in space: LayoutSpace,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> (allocation: InsetAllocation, room: Rect, content: Rect?) {
        let allocation = SafeAreaInsetArithmetic.allocate(
            path.bands, whole: space.whole, safe: space.safe, ground: space.ground
        ) { index, across in
            guard let layer = path.insets[index].insetLayer else { return 0 }
            let side = path.bands[index].side
            let measured = side.runsAcross ? measure(layer, across, nil) : measure(layer, nil, across)
            return side.runsAcross ? measured.height : measured.width
        }
        let room = allocation.room(under: path.under)
        // The content stands by the single-child arithmetic, aligned as its holder - the last view on the path that
        // shows one - lays it out; a scroller it is keeps clear what covers it there.
        let holder = path.passed.last { $0.type != .anchor } ?? self
        let content = path.content.flatMap { content -> Rect? in
            guard content.bool(.isVisible) != false else { return nil }
            return withoutActuallyEscaping(measure) { measure in
                SingleChildArithmetic.place(
                    of: MeasuredChild(values: content.layoutValues, isShown: true) { measure(content, $0, $1) },
                    in: room, direction: holder.layoutDirection)
            }
        }
        return (allocation, room, content)
    }

    private func insetPlaces(
        in bounds: Rect, space: LayoutSpace, room isRooms: Bool, path: InsetPath,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> InsetChainPlaces {
        let (allocation, room, content) = insetPlacement(path, in: space, measure: measure)
        var frames: [UInt64: Rect] = [:]
        for element in path.passed.dropFirst() { frames[element.mount] = bounds }
        for (inset, place) in zip(path.insets, allocation.places) {
            if let layer = inset.insetLayer { frames[layer.mount] = place.layer }
        }
        if let element = path.content, let content { frames[element.mount] = content }
        let viewport = path.content.flatMap { element in
            content.map {
                Self.viewport(
                    from: element, at: $0, within: space.whole, measure: measure)
            }
        }
        let clearance = SafeAreaArithmetic.clearance(room: viewport ?? room, safe: allocation.safe)
        let (whole, safe) = (space.whole, allocation.safe)
        let covered = Set<RoomSide>([
            safe.y > whole.y ? .top : nil, safe.x > whole.x ? .left : nil,
            safe.y + safe.height < whole.y + whole.height ? .bottom : nil,
            safe.x + safe.width < whole.x + whole.width ? .right : nil,
        ].compactMap { $0 })
        let standing = (isRooms ? ScrollEdgeSurfaces.bars(whole: space.whole, safe: space.safe) : [])
            + zip(path.insets, allocation.places).map { inset, place in
                (side: place.side, ground: place.ground, layer: place.layer, owner: inset.insetLayer?.mount)
            }
        return InsetChainPlaces(
            frames: frames, content: path.content, contentRoom: room, places: allocation.places, clearance: clearance,
            edges: ScrollEdgeSurfaces.over(viewport ?? room, standing: standing), path: path.passed, covered: covered,
            under: path.under.intersection(covered))
    }
}
