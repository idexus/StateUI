// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// Where the views of an inset chain stand, worked out from its first inset, the same on every host: each view on its
/// content path in the whole room, each inset's layer at its band's place, and the content the author wrote in the
/// room left it, by its own size, margins and alignment as its holder lays it out.
/// Design: docs/design/host/layout.md#an-inset-chain
@_spi(Host) public struct InsetChainPlaces {
    /// Where each view on the path, each layer and the content stand, in the chain's own coordinates.
    private let frames: [ObjectIdentifier: Rect]
    /// The content the author wrote at the chain's end; nil where it ends in an inset holding none.
    public let content: MountedElement?
    /// The room that content stands in: what the bands leave safe, out to the whole room on each side it runs under.
    public let contentRoom: Rect
    /// Each band's place, the outermost first.
    public let places: [InsetAllocation.Place]
    /// What a scroller the content is, or holds alone, keeps clear where it stands in the content's room: each band
    /// and bar counted once, by what of it covers that window of the scroller.
    public let clearance: Clearance
    /// The surfaces over each edge of that window - the room's bars, each band from its ground to its layer - as far
    /// in from the window's edge as they stand, the outermost first.
    let edges: [RoomSide: [EdgeSurface]]
    /// The views on the path, its first inset first.
    let path: [MountedElement]

    /// The sides something stands over the room on - a band, a bar - and those of them the content runs under.
    let covered: Set<RoomSide>
    let under: Set<RoomSide>

    /// Where the chain stands its views, each told by its identity: two chains standing alike place alike.
    struct Standing: Equatable {
        let frames: [ObjectIdentifier: Rect]
        let content: ObjectIdentifier?
        let contentRoom: Rect
        let clearance: Clearance
        let edges: [RoomSide: [EdgeSurface]]
        let covered: Set<RoomSide>
        let under: Set<RoomSide>
    }

    var standing: Standing {
        Standing(
            frames: frames, content: content.map(ObjectIdentifier.init), contentRoom: contentRoom, clearance: clearance,
            edges: edges, covered: covered, under: under)
    }

    /// Where `element` - a view on the path, an inset's layer, or the content - stands; nil for a content hidden and
    /// any other view.
    public func frame(of element: MountedElement) -> Rect? { frames[ObjectIdentifier(element)] }

    init(
        frames: [ObjectIdentifier: Rect], content: MountedElement?, contentRoom: Rect, places: [InsetAllocation.Place],
        clearance: Clearance, edges: [RoomSide: [EdgeSurface]], path: [MountedElement], covered: Set<RoomSide>,
        under: Set<RoomSide>
    ) {
        (self.frames, self.content, self.contentRoom, self.places, self.clearance, self.path) =
            (frames, content, contentRoom, places, clearance, path)
        (self.edges, self.covered, self.under) = (edges, covered, under)
    }
}

/// What one chain reaching a scroller gives it: what it keeps clear of it and the surfaces it stands over its edges.
struct ChainContribution {
    let head: Weak<MountedElement>
    let clearance: Clearance
    let edges: [RoomSide: [EdgeSurface]]
}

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

    /// Where the scroller `content` is, or holds alone, stands with `content` at `start`: each view on the way to it
    /// places its child as its own arithmetic does - a ZStack and a scope by its area and alignment, a stack along its
    /// axis, a deeper chain where its own bands leave its content - measured (`measure`) as its holder measures; any
    /// other stands it in what its padding leaves, its margins clear, filling the rest - and of that, what shows: what
    /// stands in `room`, the chain's, and in each view on the way that clips what it holds. Nothing covers it past
    /// them; a scroller that shows nothing is empty. `start` itself where `content` holds no scroller alone.
    /// Design: docs/design/host/layout.md#an-inset-chain
    @MainActor
    static func viewport(
        from content: MountedElement, at start: Rect, within room: Rect,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Rect {
        let walk = content.scrollerWalk
        guard walk.last?.isScroller == true else { return start }
        var (shown, frame, index) = (room, start, 0)
        while index + 1 < walk.count {
            let (holder, child) = (walk[index], walk[index + 1])
            if holder.bool(.clipsContent) == true { shown = shown.intersection(frame) }
            // A deeper chain stands its content where its own bands leave it, and the walk goes on from there.
            if holder.type == .safeAreaInset, let inner = holder.insetChainPlaces(
                   in: frame, space: nil, measure: measure),
               let content = inner.content, let at = walk.firstIndex(where: { $0 === content }), at > index,
               let placed = inner.frame(of: content) {
                (frame, index) = (placed, at)
                continue
            }
            index += 1
            if let placed = place(child, by: holder, in: frame, measure: measure) {
                frame = placed
                continue
            }
            guard !holder.wrapsContent else { continue }
            let (padding, direction) = (holder.insets(.padding), holder.layoutDirection)
            let inside = padding.sides(in: direction), margin = child.layoutValues.margin.sides(in: direction)
            let (left, top) = (inside.left + margin.left, inside.top + margin.top)
            frame = Rect(
                x: frame.x + left, y: frame.y + top,
                width: max(0, frame.width - left - inside.right - margin.right),
                height: max(0, frame.height - top - inside.bottom - margin.bottom))
        }
        return frame.intersection(shown)
    }

    /// Where `holder` stands `child` in `frame` by its own arithmetic - a ZStack by the child's area and alignment, a
    /// scope as the ZStack it is, a stack along its axis and on its lines, a grid in its cell, a layout program where
    /// it last stood it - measured (`measure`) as the holder measures; nil for any other holder.
    /// Design: docs/design/host/layout.md#an-inset-chain
    @MainActor
    static func place(
        _ child: MountedElement, by holder: MountedElement, in frame: Rect,
        measure: (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) -> Rect? {
        withoutActuallyEscaping(measure) { measure in
            let item = MeasuredChild(values: child.layoutValues, isShown: true) { measure(child, $0, $1) }
            let (padding, direction) = (holder.insets(.padding), holder.layoutDirection)
            switch holder.type {
            case .zStack:
                return ZStackArithmetic.places(of: [item], in: frame, padding: padding, direction: direction).first
                    .flatMap { $0 } ?? frame
            case .stack:
                let values = ElementValues<StackContract>(changed: [], reading: { holder.value($0) })
                return StackArithmetic.places(
                    of: [item], orientation: values[StackContract.orientation] ?? .vertical,
                    spacing: values[StackElementContract.spacing] ?? 0, lines: StackArithmetic.Lines(values),
                    padding: padding, in: frame, direction: direction
                ).first.flatMap { $0 } ?? frame
            case .grid:
                let values = ElementValues<GridContract>(changed: [], reading: { holder.value($0) })
                return GridArithmetic.places(
                    of: [item], rows: values[GridContract.rows] ?? [], columns: values[GridContract.columns] ?? [],
                    rowSpacing: values[GridContract.rowSpacing] ?? 0,
                    columnSpacing: values[GridContract.columnSpacing] ?? 0,
                    padding: padding, in: frame, direction: direction
                ).first.flatMap { $0 } ?? frame
            case .layout:
                guard let run = holder.placements, let index = holder.programPlacedChildren.firstIndex(of: child.mount),
                      run.places.indices.contains(index)
                else { return nil }
                let room = Rect(x: 0, y: 0, width: frame.width, height: frame.height)
                let place = run.direction.places(run.writtenPlace(of: index), in: room)
                return Rect(x: frame.x + place.x, y: frame.y + place.y, width: place.width, height: place.height)
            default:
                return nil
            }
        }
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

    /// The room - a page, a popover - whose content this view is, or stands for on its content path; nil for any other:
    /// it places its content by the edges it ignores.
    private var roomOfContent: MountedElement? {
        var (child, each) = (self, parent)
        while let element = each {
            if element.isRoom { return element.arrangedChildren.first === child ? element : nil }
            guard element.forwardsContent(to: child) else { return nil }
            (child, each) = (element, element.parent)
        }
        return nil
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

    /// Told this view's holder places its children by `chain`: the scroller the chain's content is, or holds alone,
    /// keeps the chain's clearance as its first inset's part; and where the chain stands otherwise than when this
    /// holder last placed by it, every view below this one on the path lays its children out again, its own frame
    /// as it stood. Called by the holder of every view on a chain's path as it places, before it places a child.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    public func placesChildren(by chain: InsetChainPlaces) {
        Self.keepChainClear(chain, head: insetChainHead)
        guard chainStood != chain.standing else { return }
        chainStood = chain.standing
        for view in chain.path.drop(while: { $0 !== self }).dropFirst() { view.native.layOutAgain() }
    }

    /// Has the scroller `chain`'s content is, or holds alone, keep the chain's clearance as `head`'s contribution to
    /// its one chain part - in one update, the part standing there replaced, and the room's own part let go where this
    /// is the room's chain - and has the scroller `head` reached before keep what is left of its part.
    private static func keepChainClear(_ chain: InsetChainPlaces, head: MountedElement?) {
        for view in chain.path where view !== head { view.chainScroller = nil }
        guard let head else { return }
        let scroller = chain.content?.pageScroller
        let kept = head.chainScroller.flatMap { head.tree?.element(mount: $0) }
        head.chainScroller = scroller?.mount
        if let kept, kept !== scroller { kept.keepLiveChainPart() }
        let shows = chain.content.flatMap(chain.frame(of:)) != nil && !head.isParked
        head.stillSurfaces = scroller == nil && shows ? chain.edges : nil
        head.stillEdgesTurned()
        guard let scroller, !head.isParked else { return }
        if let tree = scroller.tree, !tree.chainScrollers.contains(where: { $0 === scroller }) {
            tree.chainScrollers.append(scroller)
        }
        scroller.chainContributions[head.mount] = ChainContribution(
            head: Weak(head), clearance: chain.clearance, edges: chain.edges)
        scroller.keepLiveChainPart()
    }

    /// Keeps as this scroller's one chain part the widest, side by side, of what the chains reaching it keep clear of
    /// it - each from its edge, so the widest is all they cover together - in one update; with none left, the part
    /// stands for a chain still reaching it to replace, and goes where none does. `whereOneWent` keeps it as it stands
    /// unless a contribution went.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    fileprivate func keepLiveChainPart(whereOneWent: Bool = false) {
        let before = chainContributions.count
        chainContributions = chainContributions.filter { $0.value.head.object?.reaches(self) == true }
        guard let native = native.insetScroller, !whereOneWent || chainContributions.count < before else { return }
        guard !chainContributions.isEmpty else {
            if before > 0, !reachedByAChain { letGoOfChainPart() }
            return
        }
        let part = chainContributions.keys.sorted().reduce(into: Clearance.none) { part, key in
            guard let each = chainContributions[key]?.clearance else { return }
            part = Clearance(top: max(part.top, each.top), left: max(part.left, each.left),
                             bottom: max(part.bottom, each.bottom), right: max(part.right, each.right))
        }
        chainPartStands = true
        if roomKeepingIt?.roomChainHead != nil {
            native.keepClear(page: .none, part: part, by: mount, roomKeeps: false)
        } else {
            native.keepLocal(part, by: mount)
        }
        scrollEdgesTurned()
    }

    /// Lets go of the chain part this scroller keeps - the room it is the scroller of keeping its own part again in
    /// the same update.
    fileprivate func letGoOfChainPart() {
        chainPartStands = false
        guard let native = native.insetScroller else { return }
        if let room = roomKeepingIt {
            native.keepClear(page: room.ownClearance, part: .none, by: mount, roomKeeps: true)
        } else {
            native.keepLocal(.none, by: mount)
        }
        scrollEdgesTurned()
    }

    /// The room this scroller is the scroller of, which says its space; nil for any other view.
    var roomKeepingIt: MountedElement? {
        var each = parent
        while let element = each, !element.isRoom { each = element.parent }
        guard let room = each, room.roomSpace != nil, room.pageScroller === self else { return nil }
        return room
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
                var frame = SafeAreaArithmetic.room(
                    safe: space.safe, whole: space.whole, edges: room.contentIgnoresSafeArea, direction: room.layoutDirection)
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
                    whole: onBounds(local.whole), safe: onBounds(local.safe), ground: onBounds(local.ground),
                    regions: local.regions)
            }
        }
        return head.insetChainPlaces(in: bounds, space: space, measure: measure)
    }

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
        guard space != roomSpace else { return }
        roomSpace = space
        roomChainHead?.native.layOutAgain()
    }

    /// Has `scroller`, the one this room's content is, keep the room's own part in one update - its `ownClearance`,
    /// its views measured by `measure`, or none while a chain's part stands there - a chain's part no chain reaches
    /// any more let go with it: never nothing on the way.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    public func keepClear(
        on scroller: any InsetScroller,
        measure: @escaping @MainActor (_ view: MountedElement, _ width: Double?, _ height: Double?) -> Size
    ) {
        roomMeasure = measure
        let page = chainKeepsClearance ? .none : ownClearance
        defer {
            pageScroller?.scrollEdgesTurned()
            barEdgesTurned()
        }
        guard let element = pageScroller, element.native.insetScroller === scroller,
              scroller.scrollClearances.local[element.mount] != nil, !element.reachedByAChain
        else { return scroller.keepClear(page) }
        element.chainContributions = [:]
        element.chainPartStands = false
        scroller.keepClear(page: page, part: .none, by: element.mount, roomKeeps: !chainKeepsClearance)
        tree?.chainScrollers.removeAll { $0 === element }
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
        guard let space = roomSpace else { return nil }
        let room = SafeAreaArithmetic.room(
            safe: space.safe, whole: space.whole, edges: contentIgnoresSafeArea, direction: layoutDirection)
        guard let measure = roomMeasure, let content = arrangedChildren.first else { return (room, space) }
        let shown = Self.viewport(from: content, at: room, within: space.whole, measure: measure)
        return (shown, space)
    }

    /// Whether a chain at this room's content keeps the whole clearance its scroller keeps, by the space the room's
    /// host gave it - while a chain's part stands there, whichever chain stood it: the room keeps none of its own.
    public var chainKeepsClearance: Bool {
        roomSpace != nil && roomChainHead != nil && pageScroller?.chainPartStands == true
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
        let allocation = SafeAreaInsetArithmetic.allocate(
            path.bands, whole: space.whole, safe: space.safe, ground: space.ground
        ) { index, across in
            guard let layer = path.insets[index].insetLayer else { return 0 }
            let side = path.bands[index].side
            let measured = side.runsAcross ? measure(layer, across, nil) : measure(layer, nil, across)
            return side.runsAcross ? measured.height : measured.width
        }
        var frames: [ObjectIdentifier: Rect] = [:]
        for element in path.passed.dropFirst() { frames[ObjectIdentifier(element)] = bounds }
        for (inset, place) in zip(path.insets, allocation.places) {
            if let layer = inset.insetLayer { frames[ObjectIdentifier(layer)] = place.layer }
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
        if let element = path.content, let content { frames[ObjectIdentifier(element)] = content }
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

/// A child the single-child arithmetic sizes and places by its values and its holder's measure - which, as every
/// layout child's, takes its stated size and leaves its margins to the arithmetic.
@MainActor
private struct MeasuredChild: LayoutChild {
    let values: LayoutValues
    let isShown: Bool
    let measure: (_ width: Double?, _ height: Double?) -> Size

    func size(offered width: Double?) -> Size { size(offered: width, height: nil) }
    func size(offered width: Double?, height: Double?) -> Size { measure(width, height) }
    func firstBaseline(offered width: Double?) -> Double? { nil }
}

extension MountedTree {
    /// The scrollers keeping a chain's part let it go once a patch is applied where no chain reaches them any more - a
    /// chain taken away, its successor never placed, the scroller parked or gone; one a chain still reaches keeps it
    /// for that chain to replace as it places.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func letGoOfUnreachedChainParts() {
        chainScrollers = chainScrollers.filter { scroller in
            if scroller.reachedByAChain {
                scroller.keepLiveChainPart(whereOneWent: true)
                return true
            }
            scroller.chainContributions = [:]
            scroller.letGoOfChainPart()
            return false
        }
    }
}

extension MountedElement {
    /// Has each chain reading its scroller's window through this view lay out again, this view standing what it holds
    /// otherwise - a layout program moving it, a clip turned - though nothing of its own size turned.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func windowTurned() {
        var each = parent
        while let element = each {
            if element.type == .safeAreaInset, element.insetChainHead === element,
               InsetPath(from: element).content?.scrollerWalk.contains(where: { $0 === self }) == true {
                element.native.layOutAgain()
            }
            each = element.parent
        }
    }

    /// Has each chain seeking its scroller through this view, whose children turned, lay out again where it finds
    /// another there than it last placed by, or none - though this view stands as it stood.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    func chainScrollerTurned() {
        var (child, each) = (self, parent)
        while let element = each {
            let forwards = element.forwardsContent(to: child)
            guard forwards || element.type != .safeAreaInset && element.arrangedChildren.count == 1 else { return }
            if element.type == .safeAreaInset, element.chainStood != nil, element.insetChainHead === element,
               InsetPath(from: element).content?.pageScroller?.mount != element.chainScroller {
                element.native.layOutAgain()
            }
            (child, each) = (element, element.parent)
        }
    }

    /// Whether this inset reaches `scroller` as the tree stands now - active, the first of its chain, out of any scope's
    /// keeping, the chain's content the scroller or holding it alone - whatever it last placed by.
    func reaches(_ scroller: MountedElement) -> Bool {
        lifecycle == .active && insetChainHead === self && !isParked
            && InsetPath(from: self).content?.pageScroller === scroller
    }

    /// Whether this view stands in the private structure of a scope above it - its keeping - with whatever chain holds
    /// it there.
    fileprivate var isParked: Bool {
        var (child, each) = (self, parent)
        while let element = each {
            if element.wrapsContent, !element.standsContentInItsOwnRoom, !element.standsOnItsPath(child) { return true }
            (child, each) = (element, element.parent)
        }
        return false
    }

    /// Whether this scroller stands in the tree as what a chain's content is, or holds alone - a scroller parked by an
    /// identity scope, alone or with its chain, stands on no chain's path.
    fileprivate var reachedByAChain: Bool {
        guard lifecycle == .active, !isParked else { return false }
        var each = parent
        while let element = each {
            if element.type == .safeAreaInset, let head = element.insetChainHead,
               InsetPath(from: head).content?.pageScroller === self {
                return true
            }
            each = element.parent
        }
        return false
    }
}
