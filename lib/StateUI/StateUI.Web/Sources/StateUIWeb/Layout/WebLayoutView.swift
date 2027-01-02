// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A StateUI layout over the browser's own: a stack is a flexbox, a grid a CSS grid, a ZStack one cell its children
/// share, a page or a window's room a grid of one cell. The browser measures and places; each child's margin,
/// alignments and sizes are written as its CSS.
/// Design: docs/design/platforms/web/layout.md#a-layout-is-the-browsers
@MainActor
class WebLayoutView: WebDOMView {
    /// How the layout sets its children.
    enum Arrangement: Equatable {
        /// One after another along an axis, a flexbox.
        case stack(Orientation)

        /// One child in the whole room, a grid of one cell.
        case single

        /// In the cells of rows and columns, a CSS grid.
        case grid

        /// One over another, each in its area or where a placing run puts it.
        case layers
    }

    private(set) var arrangement: Arrangement

    /// The children's views and what each one's place reads, in order: read when first wanted and kept until the
    /// children are set again, so a child a run places never reads it.
    /// Design: docs/design/platforms/web/layout.md#a-placing-run
    private(set) var children: [WebDOMView] = []
    /// The DOM container that owns children's physical coordinates.
    var childContainer: WebDOMView { self }
    private var readValues: [() -> LayoutValues] = []
    private var valuesRead: [LayoutValues?] = []

    /// Each child's mounted element, by number, and how it enters as it is given its first place: what its place travels by.
    private var travelers: [(mount: UInt64, enter: ((LayoutEntry) -> Void)?)] = []

    /// The views of the children kept as they leave, standing out of the flow where they were drawn, with their
    /// mounts; and every view the layout presents, by mount, in the order they stand.
    /// Design: docs/design/platforms/web/layout.md#a-view-kept-as-it-leaves
    private var leaving: [WebDOMView] = []
    private var keptMounts: [UInt64] = []
    private var presented: [UInt64] = []

    /// Whether the layout keeps a child that left: a stack, a grid and a ZStack do, a room of one child does not.
    var keepsLeaving: Bool { arrangement != .single }

    /// Where the children travel to their places, and who reads their places on the page; nil while they stand at
    /// once wherever the browser lays them out.
    let places = TravelingPlaces()
    weak var placing: WebPlacements?

    /// A grid's tracks as the element defines them.
    private var rows = Thresholds<[GridLength]>([])
    private var columns = Thresholds<[GridLength]>([])
    private var gridWidth = Double.infinity
    private var gridInterval = 0.0..<Double.infinity
    private var gridFollower: Int?

    /// The room inside the layout's edge, which a ZStack's areas stand in.
    private(set) var padding = Insets(0)

    /// A ZStack's placing run; nil while each child stands in its own area.
    private var placements: HostPlacements?

    /// The run a custom layout's program stands its children by in a room, asked as the browser first lays it out
    /// (`MountedElement.placementInRoom`).
    /// Design: docs/design/host/layout.md#placed-in-the-pass
    var placementInRoom: (@MainActor (Size) -> HostPlacements?)?

    /// Whether an inset chain's places stand the layout's children: its children set anew, a layout under it laid out
    /// anew, or its own room turned has it work them out again in the same call.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    var placesByChain = false {
        didSet {
            guard placesByChain != oldValue else { return }
            if placesByChain {
                chainRoomFollower = followSize { [weak self] in if let self { placing?.layOutAgain(self) } }
            } else if let follower = chainRoomFollower {
                stopFollowingSize(follower)
                chainRoomFollower = nil
                standByChain(nil)
            }
        }
    }
    private var chainRoomFollower: Int?

    /// Works out the chain's places in the room the browser gave the layout and stands its children by them
    /// (`standByChain`), asked in the pass that lays it out - before its children's places are read, so they travel
    /// there as every layout's do.
    /// Design: docs/design/host/layout.md#a-chains-places-turning
    var standsChainInRoom: (@MainActor (Size) -> Void)?

    /// What an inset's layer draws while content passes under it; nil until any does.
    private var insetGround: WebInsetGround?

    /// Shows `ground` under the inset this layer holds; none for nil.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func showGround(_ ground: InsetGround?) {
        guard ground != nil || insetGround != nil else { return }
        let shown = insetGround ?? WebInsetGround(in: self)
        insetGround = shown
        shown.show(ground)
    }

    override func release() {
        insetGround?.release()
        insetGround = nil
        super.release()
    }

    /// Where the chain stands each child, in order; nil while no chain stands them.
    private(set) var chainFrames: [Rect?]?

    /// Stands each child at an absolute box of its place in `frames`, a child with none by its own values, and every
    /// one by its own values again for none: where the browser lays them out is where they travel to.
    func standByChain(_ frames: [Rect?]?) {
        guard frames != chainFrames else { return }
        chainFrames = frames
        for (index, view) in children.enumerated() {
            if let frames, index < frames.count, let rect = frames[index] {
                standInChain(view, at: rect)
            } else {
                place(view, values(at: index))
            }
        }
    }

    /// Stands `view` at the absolute box `rect`: the place counts its margins already, and no slot bounds it.
    private func standInChain(_ view: WebDOMView, at rect: Rect) {
        if view.placedByRun != nil { letGoOfOuterPlace(view) }
        view.standsByChain = true
        view.style("position", "absolute")
        view.style("grid-area", nil)
        view.style("left", WebCSS.signedPixels(rect.x))
        view.style("top", WebCSS.signedPixels(rect.y))
        view.style("width", WebCSS.pixels(rect.width))
        view.style("height", WebCSS.pixels(rect.height))
        for name in ["right", "bottom", "min-width", "min-height"] { view.style(name, nil) }
        view.style("max-width", "none")
        view.style("max-height", "none")
        for (side, _) in WebCSS.sides(nil, margin: true) { view.style("margin-\(side)", nil) }
    }

    /// The ways the layout scrolls its child, which there is no larger than its room.
    var scrolls = (across: false, down: false) {
        didSet { if scrolls != oldValue { placeAll() } }
    }

    func takeLocalValues(_ take: Bool) {
        WebRelay.takeParts(node, take)
    }

    /// Whether the surface's proposal refuses the value where it is dragged now: the browser shows no drop there.
    func refuseLocalValues(_ refuse: Bool) {
        WebRelay.refuseParts(node, refuse)
    }

    init(tag: String = "div", arrangement: Arrangement) {
        self.arrangement = arrangement
        super.init(tag: tag)
        switch arrangement {
        case .stack(let orientation):
            style("display", "flex")
            style("flex-direction", orientation == .vertical ? "column" : "row")
        case .single, .layers:
            style("display", "grid")
            style("grid-template", "minmax(0, 1fr) / minmax(0, 1fr)")
            if arrangement == .layers { style("position", "relative") }
        case .grid:
            style("display", "grid")
            style("place-content", "start")
        }
    }

    /// Applies both gaps together so an unstated line gap follows the current spacing in either orientation.
    func setStack(orientation: Orientation, spacing: Double, lines: StackArithmetic.Lines) {
        let turned = arrangement != .stack(orientation)
        arrangement = .stack(orientation)
        style("flex-direction", orientation == .vertical ? "column" : "row")
        let lineGap = lines.spacing(inheriting: spacing)
        let rowGap = orientation == .vertical ? spacing : lineGap
        let columnGap = orientation == .vertical ? lineGap : spacing
        style("row-gap", rowGap == 0 ? nil : WebCSS.pixels(rowGap))
        style("column-gap", columnGap == 0 ? nil : WebCSS.pixels(columnGap))
        switch lines {
        case .one:
            style("flex-wrap", nil)
            style("align-content", nil)
            style("justify-content", nil)
        case .wrapped(_, let alignment):
            style("flex-wrap", "wrap")
            style("align-content", "flex-start")
            style("justify-content", alignment == .center ? "center" : alignment == .end ? "flex-end" : nil)
        }
        if turned { placeAll() }
    }

    /// The room left between a grid's rows and between its columns.
    func setGridSpacing(rows: Double, columns: Double) {
        style("row-gap", rows == 0 ? nil : WebCSS.pixels(rows))
        style("column-gap", columns == 0 ? nil : WebCSS.pixels(columns))
    }

    /// A grid's tracks, written with its children's cells.
    func setTracks(rows: Thresholds<[GridLength]>, columns: Thresholds<[GridLength]>) {
        self.rows = rows
        self.columns = columns
        followGridWidth()
        writeTracks()
    }

    override func setPadding(_ padding: Insets?) {
        self.padding = padding ?? Insets(0)
        super.setPadding(padding)
        if gridFollower != nil { updateGridWidth() }
    }

    /// A ZStack's areas stand from its start side, so its children stand again as it turns.
    override func setDirection(_ direction: LayoutDirection) {
        let turned = isRightToLeft != (direction == .rightToLeft)
        super.setDirection(direction)
        if turned, arrangement == .layers { placeAll() }
    }

    /// The layout's own box: what fills it, its outline inside its edge, its shape, and whether it cuts what it holds.
    func setBox(background: MemberValue?, stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?, clips: Bool) {
        let material = HostMaterial(background)
        setBox(WebBox(
            fill: material.paint, stroke: stroke, lineWidth: lineWidth, shape: shape,
            material: material.blur == nil ? nil : material))
        style("overflow", clips ? "hidden" : nil)
    }

    /// Whether a click beside the layout's children goes on to what is under it; one on a child stays the child's.
    func setLetsInputThrough(_ lets: Bool) {
        attribute("data-lets-through", lets ? "" : nil)
    }

    /// What fills the layout's box.
    override func setBackground(_ value: MemberValue?) {
        let material = HostMaterial(value)
        var box = paintedBox
        box.fill = material.paint
        box.material = material.blur == nil ? nil : material
        setBox(box)
    }

    /// Where a ZStack's placing run puts its children; nil to stand each in its own area.
    func setPlacement(_ placements: HostPlacements?) {
        guard placements != self.placements else { return }
        self.placements = placements
        placeAll()
    }

    /// The children's views in the order the document holds them: the order the page is read in.
    private var readInOrder: [WebDOMView] = []

    /// Puts `items` in the element in the order they are read - their own, unless `reading` says another - where it
    /// holds them otherwise, and writes each one's place; a child this layout no longer holds leaves the element.
    /// Design: docs/design/platforms/web/layout.md#children-in-order
    func setItems(
        _ items: [(view: WebDOMView, values: () -> LayoutValues)],
        travelers: [(mount: UInt64, enter: ((LayoutEntry) -> Void)?)] = [],
        leaving kept: [(mount: UInt64, view: WebDOMView)] = [], presented: [UInt64] = [],
        reading: [WebDOMView]? = nil
    ) {
        // A child kept as it leaves stands out of the flow where it is drawn, before anything around it moves.
        for (_, view) in kept where !view.isReleased && !leaving.contains(where: { $0 === view }) {
            WebRelay.standOut(view.node)
        }
        let standing = kept.filter { !$0.view.isReleased }
        (leaving, keptMounts, self.presented) = (standing.map(\.view), standing.map(\.mount), presented)
        let views = items.map(\.view)
        let read = reading ?? views
        if !read.elementsEqual(readInOrder, by: ===) {
            for (index, view) in read.enumerated() { WebRelay.insert(view.node, into: childContainer.node, at: index) }
            readInOrder = read
        }
        // A child let go of first - a page popped - is gone from the page already, and its number names nothing.
        for gone in children where !gone.isReleased && gone.placingLayout === self
            && !items.contains(where: { $0.view === gone }) && !leaving.contains(where: { $0 === gone }) {
            WebRelay.detach(gone.node)
            gone.placingLayout = nil
        }
        children = views
        readValues = items.map(\.values)
        valuesRead = Array(repeating: nil, count: items.count)
        self.travelers = travelers
        for (index, view) in views.enumerated() where view.placingLayout !== self {
            if view.stoodInALayout { view.leaveLayout() }
            // A layout that moves nothing ends the travel the view was on in the one before.
            if view.stoodInALayout, arrangement == .single, travelers.indices.contains(index) {
                places.travelingLayouts?.remove(mount: travelers[index].mount)
            }
            (view.placingLayout, view.stoodInALayout) = (self, true)
        }
        if arrangement == .grid { followGridWidth(); writeTracks() }
        placeAll()
        if placesByChain { placing?.layOutAgain(self) }
    }

    /// Whether the children travel to their places: a stack's, a grid's, a ZStack's in their areas.
    var travels: Bool {
        switch arrangement {
        case .stack, .grid: true
        case .layers: placements?.places.isEmpty ?? true
        case .single: false
        }
    }

    /// Stands the child at `index` at `slot`, where the browser laid it out, or on its way there.
    func place(_ child: WebDOMView, at index: Int, slot: Rect) {
        let traveler = index < travelers.count ? travelers[index] : (mount: 0, enter: nil)
        places.place(
            child, mount: traveler.mount, at: slot, values: values(at: index),
            natural: { WebRelay.fitting(child.node, width: $0) }, enter: traveler.enter)
    }

    private func placeAll() {
        if travels { placing?.arrange(self) }
        let run = arrangement == .layers ? placements?.places ?? [] : []
        for (index, view) in children.enumerated() {
            if index < run.count, let placements {
                placeByRun(view, placements, at: index)
            } else if let frames = chainFrames, index < frames.count, let rect = frames[index] {
                standInChain(view, at: rect)
            } else {
                place(view, values(at: index))
            }
        }
        orderChildren()
    }

    /// Writes each child's place back to front as the layout draws them, as its z-index: children sharing room - a
    /// grid's in their order, a ZStack's in its run's - always, else a child standing out of the page's flow, a
    /// shape, rises over the later ones; a stack's while a shared transition carries one of them in front, or a
    /// view kept as it leaves stands after the one it stood after.
    /// Design: docs/design/host/layout.md#drawing-order
    func orderChildren() {
        let run = arrangement == .layers ? placements?.places ?? [] : []
        let mounts = children.indices.map { $0 < travelers.count ? travelers[$0].mount : 0 }
        let standing = leaving.isEmpty ? mounts : presented
        var views: [UInt64: WebDOMView] = [:]
        for (index, view) in children.enumerated() { views[mounts[index]] = view }
        for (index, mount) in keptMounts.enumerated() where index < leaving.count { views[mount] = leaving[index] }
        // With none leaving the children stand in their order, told apart by place: views with no mount share one.
        let standingViews: [WebDOMView?] = leaving.isEmpty ? children : standing.map { views[$0] }
        let ordered = places.drawingOrder(of: standing, kept: Set(keptMounts), placedBy: run)
            .compactMap { standingViews[$0] }
        let held = children + leaving
        let inOrder = ordered.count == held.count && zip(ordered, held).allSatisfy { $0 === $1 }
        let writes = arrangement == .layers || arrangement == .grid || !inOrder
        for view in held {
            let place = ordered.firstIndex { $0 === view }
            view.style("z-index", writes ? place.map(String.init) : nil)
        }
    }

    /// What the child at `index` states of its own place, read once since the children were set.
    private func values(at index: Int) -> LayoutValues {
        let value = rawValues(at: index)
        return arrangement == .grid ? value.inGrid(width: gridWidth) : value
    }

    private func followGridWidth() {
        let varies = rows.varies || columns.varies || readValues.indices.contains { rawValues(at: $0).variesByWidth }
        if varies, gridFollower == nil {
            gridFollower = followSize { [weak self] in self?.updateGridWidth() }
            gridWidth = GridArithmetic.innerWidth(laidOutSize.width, padding: padding)
        } else if !varies, let follower = gridFollower {
            stopFollowingSize(follower)
            gridFollower = nil
            gridWidth = .infinity
        }
    }

    private func updateGridWidth() {
        let width = GridArithmetic.innerWidth(laidOutSize.width, padding: padding)
        gridWidth = width
        guard !gridInterval.contains(width) else { return }
        writeTracks()
        placing?.arrange(self)
        for index in children.indices where rawValues(at: index).variesByWidth {
            writeCell(children[index], values(at: index))
        }
    }

    private func rawValues(at index: Int) -> LayoutValues {
        if let read = valuesRead[index] { return read }
        let read = readValues[index]()
        valuesRead[index] = read
        return read
    }

    /// Writes where `view` stands in this layout: its margin, its stated sizes and their bounds, and its alignment
    /// across its slot - in a grid's cell, along both axes.
    /// Design: docs/design/platforms/web/layout.md#a-childs-place
    func place(_ view: WebDOMView, _ values: LayoutValues) {
        letGoOfOuterPlace(view)
        for (side, length) in WebCSS.sides(values.margin, margin: true) { view.style("margin-\(side)", length) }
        // A child is no larger than its slot - across a stack, in a cell, an area or a room it does not scroll in.
        let area = arrangement == .layers ? values.area.map { box(of: $0, margin: values.margin) } : nil
        let boundAcross = arrangement != .stack(.horizontal) && !scrolls.across ? area?.width ?? "100%" : nil
        let boundDown = arrangement != .stack(.vertical) && !scrolls.down ? area?.height ?? "100%" : nil
        view.style("max-width", WebCSS.most(values.maximumWidth, within: boundAcross))
        view.style("max-height", WebCSS.most(values.maximumHeight, within: boundDown))
        // A filling child takes its slot's length where the browser would not stretch it there - in an area, which
        // stretches a control no narrower than its own size, and where its most stops it short, which CSS centers at
        // the child's own size - its most bounding it, in the slot's middle.
        // Design: docs/design/platforms/web/layout.md#a-childs-place
        let slot = { (bound: String?, margin: Double, area: String?) -> String? in
            area ?? (bound == "100%" && margin != 0 ? "calc(100% - \(WebCSS.signedPixels(margin)))" : bound)
        }
        let slotAcross = values.horizontal == 3 && values.width == nil && (area != nil || values.maximumWidth != nil)
            ? slot(boundAcross, values.margin.start + values.margin.end, area?.width) : nil
        let slotDown = values.vertical == 3 && values.height == nil && (area != nil || values.maximumHeight != nil)
            ? slot(boundDown, values.margin.top + values.margin.bottom, area?.height) : nil
        // A spacer's preferred length is what the browser measures its stack by and grows it from.
        // Design: docs/design/platforms/web/layout.md#a-spacers-preferred-length
        let asked = Self.askedLengths(values, in: arrangement)
        view.style("width", WebCSS.pixels(values.width ?? asked.width) ?? slotAcross)
        view.style("height", WebCSS.pixels(values.height ?? asked.height) ?? slotDown)
        let stopsAcross = values.width != nil || values.maximumWidth != nil
        let stopsDown = values.height != nil || values.maximumHeight != nil
        let across = WebCSS.alignment(values.horizontal, stops: stopsAcross)
        let down = WebCSS.alignment(values.vertical, stops: stopsDown)
        // The least a control's look gives it is its own size, which a size or a most the tree states, a slot it
        // fills and an area it stands in win over.
        let sized = arrangement == .layers && values.area != nil
        let fillsAcross = across == "stretch" && arrangement != .stack(.horizontal)
        let fillsDown = down == "stretch" && arrangement != .stack(.vertical)
        // A row short of room takes it from its words: the browser shrinks them alike, by their natural widths.
        let wordsInARow = arrangement == .stack(.horizontal) && values.yieldsInARow
        let yieldsAcross = stopsAcross || fillsAcross || sized || wordsInARow || asked.width != nil
        let yieldsDown = stopsDown || fillsDown || sized || asked.height != nil
        // In an area its least gives way to the area's length, as the host layer bounds it by the room it has.
        let least = { (least: Double?, yields: Bool, bound: String?) -> String? in
            guard let stated = WebCSS.pixels(least) else { return yields ? "0" : nil }
            return bound.map { "min(\(stated), \($0))" } ?? stated
        }
        view.style("min-width", least(values.minimumWidth, yieldsAcross, area?.width))
        view.style("min-height", least(values.minimumHeight, yieldsDown, area?.height))
        switch arrangement {
        case .stack(let orientation):
            // A spacer takes an equal share of the room its siblings leave; one asking a length gives it back first.
            let grows = (asked.width ?? asked.height) != nil ? "1 \(Self.givesWayFirst) auto" : "1 1 0"
            view.style("flex", values.grows(along: orientation) ? grows : wordsInARow ? "0 1 auto" : "none")
            view.style("justify-self", nil)
            view.style("align-self", orientation == .vertical ? across : down)
        case .single, .grid, .layers:
            view.style("flex", nil)
            view.style("justify-self", across)
            // A first baseline is a row's: anywhere else, the near edge.
            view.style("align-self", values.vertical == VerticalAlignment.firstBaseline.rawValue ? "start" : down)
        }
        switch arrangement {
        case .grid:
            writeCell(view, values)
        case .layers:
            placeInArea(view, area)
        default:
            break
        }
    }

    /// How far a spacer asking a length gives way ahead of its row's words: its shrink weighs this many times its
    /// preferred length against their widths, so they keep theirs until it stands at its least.
    static let givesWayFirst = 1_000_000_000

    /// The length a growing child asks along the stack it stands in, on that axis alone; nothing anywhere else.
    static func askedLengths(_ values: LayoutValues, in arrangement: Arrangement) -> (width: Double?, height: Double?) {
        guard case .stack(let orientation) = arrangement, values.grows(along: orientation) else { return (nil, nil) }
        return orientation == .horizontal ? (values.preferredWidth, nil) : (nil, values.preferredHeight)
    }

    /// The box a ZStack's child stands in: its area's edges as CSS insets from the room's - its start one from the
    /// room's start side, below nothing too - and how wide and tall the child may be within its margin.
    struct AreaBox {
        let start, top, end, bottom: String
        let width, height: String
    }

    /// The box `area` names within the padding - in points from the room's start corner, or in fractions of the room.
    /// Design: docs/design/platforms/web/layout.md#a-childs-area
    private func box(of area: Area, margin: Insets) -> AreaBox {
        let (start, top) = (padding.start, padding.top)
        let n: (Double) -> String = WebCSS.signedPixels
        switch area {
        case .absolute(let area):
            let (width, height) = (max(0, area.width), max(0, area.height))
            return AreaBox(
                start: n(start + area.x), top: n(top + area.y),
                end: "calc(100% - \(n(start + area.x + width)))", bottom: "calc(100% - \(n(top + area.y + height)))",
                width: WebCSS.pixels(width - margin.start - margin.end)!,
                height: WebCSS.pixels(height - margin.top - margin.bottom)!)
        case .proportional(let area):
            let room = "(100% - \(n(padding.start + padding.end)))"
            let tall = "(100% - \(n(padding.top + padding.bottom)))"
            let (width, height) = (max(0, area.width), max(0, area.height))
            let f: (Double) -> String = WebCSS.number
            return AreaBox(
                start: "calc(\(n(start)) + \(room) * \(f(area.x)))", top: "calc(\(n(top)) + \(tall) * \(f(area.y)))",
                end: "calc(100% - \(n(start)) - \(room) * \(f(area.x + width)))",
                bottom: "calc(100% - \(n(top)) - \(tall) * \(f(area.y + height)))",
                width: "max(0px, calc(\(room) * \(f(width)) - \(n(margin.start + margin.end))))",
                height: "max(0px, calc(\(tall) * \(f(height)) - \(n(margin.top + margin.bottom))))")
        }
    }

    /// Lets go of a run's, a chain's, a split's or an area's place of `view`.
    /// Design: docs/design/platforms/web/layout.md#a-placing-run
    private func letGoOfOuterPlace(_ view: WebDOMView) {
        let leavesAnArea = view.standsInAnArea && arrangement != .layers
        if view.placedByRun != nil || view.standsByChain || view.standsInAPane || leavesAnArea { view.standInTheFlow() }
    }

    /// A ZStack's child in its area's box, where it stands by its own size and alignments as in any slot - mirrored
    /// right to left, its start edge the room's right - else in the whole room, the one cell every child shares.
    /// Design: docs/design/platforms/web/layout.md#a-childs-area
    private func placeInArea(_ view: WebDOMView, _ area: AreaBox?) {
        // A run's drawn opacity gives way to the view's own, which a placing never touches.
        // Design: docs/design/platforms/web/layout.md#a-placing-run
        view.setOpacity(view.opacity)
        view.standsInAnArea = area != nil
        guard let area else {
            view.style("grid-area", "1 / 1 / 2 / 2")
            for side in ["left", "top", "right", "bottom"] { view.style(side, nil) }
            return view.style("position", "relative")
        }
        view.style("position", "absolute")
        view.style("grid-area", nil)
        let (start, end) = isRightToLeft ? ("right", "left") : ("left", "right")
        view.style(start, area.start)
        view.style("top", area.top)
        view.style(end, area.end)
        view.style("bottom", area.bottom)
    }

    /// A child where the run puts it, drawn as it says, over the children placed before it in the run's order.
    /// Design: docs/design/platforms/web/layout.md#a-placing-run
    private func placeByRun(_ view: WebDOMView, _ placements: HostPlacements, at index: Int) {
        // A run moves its views every frame: what has not moved is not written again, not even as words.
        // Design: docs/design/platforms/web/layout.md#a-placing-run
        let (placement, place, last) = (placements.places[index], placements.writtenPlace(of: index), view.placedByRun)
        view.placedByRun = placement
        if last == nil {
            view.standsByChain = false
            view.style("position", "absolute")
            view.style("grid-area", nil)
            // The place is a move drawn over the layout's corner, which the browser composes each frame without
            // laying the page out again, and the view its own layer to move.
            view.style("top", "0px")
            view.style("bottom", nil)
            view.style("will-change", "transform")
            // The run's size, whatever the room's: a slot's bound would squash a card a short room scales down, and
            // a least would stretch it; its place counts its margins already.
            view.style("max-width", "none")
            view.style("max-height", "none")
            view.style("min-width", nil)
            view.style("min-height", nil)
            for (side, _) in WebCSS.sides(nil, margin: true) { view.style("margin-\(side)", nil) }
        }
        // Right to left the view stands at the right corner and moves left: the mirror of its place, the room unread.
        let fromRight = placements.direction == .rightToLeft
        if last == nil || view.placedFromRight != fromRight {
            view.style(fromRight ? "right" : "left", "0px")
            view.style(fromRight ? "left" : "right", nil)
            view.placedFromRight = fromRight
        }
        if last?.bounds.width != placement.bounds.width || last?.bounds.height != placement.bounds.height {
            view.style("width", WebCSS.pixels(place.width))
            view.style("height", WebCSS.pixels(place.height))
        }
        // Drawn as the run says over what the author wrote of its opacity.
        let opacity = placement.drawnOpacity * view.opacity
        view.style("opacity", opacity >= 1 ? nil : WebCSS.number(max(0, opacity)))
        view.drawInRun(
            placements.drawing(of: index), size: Size(width: place.width, height: place.height),
            at: Point(x: fromRight ? -place.x : place.x, y: place.y))
        // A card's shade only where the run carries one: a run with none darkens no child.
        if placement.shade != HostPlacement.unshaded { (view as? WebLayoutView)?.setShadeOpacity(placement.drawnShade) }
    }

    /// Draws a placed card's shade - its second layer, over its face - as opaque as the run says.
    /// Design: docs/design/platforms/web/layout.md#a-placing-run
    func setShadeOpacity(_ opacity: Double) {
        guard arrangement == .grid, children.count > 1 else { return }
        children[1].setOpacity(opacity)
    }

    private func writeCell(_ view: WebDOMView, _ values: LayoutValues) {
        let cell = GridArithmetic.cell(of: values)
        view.style("grid-row", "\(cell.row + 1) / span \(cell.rowSpan)")
        view.style("grid-column", "\(cell.column + 1) / span \(cell.columnSpan)")
    }

    /// The grid's tracks as the host layer gives them (`GridArithmetic.tracks`): those it defines, then one share for
    /// each further one its children reach.
    private func writeTracks() {
        if gridFollower != nil {
            gridInterval = rows.interval(at: gridWidth).clamped(to: columns.interval(at: gridWidth))
            for index in readValues.indices {
                gridInterval = rawValues(at: index).gridInterval(at: gridWidth, within: gridInterval)
            }
        }
        let tracks = GridArithmetic.tracks(
            reaching: readValues.indices.map(values(at:)), rows: rows.value(at: gridWidth), columns: columns.value(at: gridWidth))
        style("grid-template-rows", WebCSS.tracks(tracks.rows))
        style("grid-template-columns", WebCSS.tracks(tracks.columns))
    }
}
