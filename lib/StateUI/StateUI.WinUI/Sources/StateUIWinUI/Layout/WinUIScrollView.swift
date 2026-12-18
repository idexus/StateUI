// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ScrollView: a StateUI layout holding WinUI's own scroller around the document it moves.
/// Design: docs/design/platforms/winui/layout.md#scrolling
@MainActor
final class WinUIScrollView: WinUILayoutView {
    /// Says, on a display frame, where the user moved the scroller from and to, in DIPs.
    var onOffsetChanged: ((Point, Point) -> Void)?

    /// Says, on a display frame, that the user's movement came to rest.
    var onScrollStopped: (() -> Void)?

    /// Asks for the display's frames: the scroller moves, or has something to say.
    var onFramesWanted: (() -> Void)?

    private(set) var orientations = Orientations.vertical

    /// Where the scroller stands, in DIPs, as it last said.
    var offset: Point { scrollerOffset.standing }

    /// The user's movement, and its rest.
    private let userScroll = UserScroll()

    let scroller = WinUIScrollerView()

    override var answering: WinUIView { scroller }
    private let document = WinUIScrollDocument()

    /// Holds the content in a stack where the scroller was given more than one child.
    private let wrapper = WinUIStackView(orientation: .vertical)
    private var wraps = false

    /// Where the scroller stands as the host knows it, the program's move on its way, and the offset the tree
    /// writes (`ScrollerOffset`).
    /// Design: docs/design/platforms/winui/layout.md#the-programs-move
    private var scrollerOffset = ScrollerOffset()

    private var bars = (vertical: ScrollIndicatorVisibility.automatic, horizontal: ScrollIndicatorVisibility.automatic)

    var onRefreshPulled: (() -> Bool)?

    /// The pull to refresh the scroller stands in while it is offered, from the first time it is.
    private(set) var refresh: WinUIRefreshView?

    /// What stands over the whole room: the pull to refresh holding the scroller, or the scroller.
    private var outermost: WinUIView { refresh.map { $0.isOffered ? $0 : scroller } ?? scroller }

    /// The direction its content is laid out in, the element's: the document and the stack holding several children
    /// take it.
    override var direction: LayoutDirection {
        didSet {
            document.direction = direction
            wrapper.direction = direction
            padDocument()
        }
    }

    /// The author's padding, and what the scroller keeps clear of a view standing over it (`keepClear`).
    private var padding = Insets(0)
    private var clearance = Clearance.none

    override init() {
        super.init()
        userScroll.onFramesWanted = { [weak self] in self?.onFramesWanted?() }
        scroller.onScrolled = { [weak self] standing in self?.scrolled(to: standing) }
        scroller.onHeld = { [weak self] holding in self?.scrollerHeld(holding) }
        scroller.placingLayout = self
        setChildren([scroller])
        configure()
    }

    /// Whether a press where the content leaves the scroller empty goes through to what stands beneath.
    func letPressesThrough(_ through: Bool) {
        scroller.letPressesThrough(through)
    }

    /// The content: one child, or several stacked down.
    @discardableResult
    override func setItems(_ items: [WinUILayoutChild]) -> Bool {
        if items.count > 1 { wraps = true }

        var changed = false
        if wraps {
            changed = wrapper.setItems(items)
            changed = document.setItems([WinUILayoutChild(view: wrapper)]) || changed
        } else {
            changed = document.setItems(items)
        }
        if changed { invalidateMeasurements() }
        return changed
    }

    override func forgetMeasurements() {
        super.forgetMeasurements()
        document.forgetMeasurements()
        wrapper.forgetMeasurements()
    }

    /// The scroller's orientations, padding, bars, and an offset the tree moved it to.
    func apply(
        orientations: Orientations, padding: Insets, verticalBar: ScrollIndicatorVisibility,
        horizontalBar: ScrollIndicatorVisibility, offset: Point?
    ) {
        if orientations != self.orientations || verticalBar != bars.vertical || horizontalBar != bars.horizontal {
            self.orientations = orientations
            bars = (verticalBar, horizontalBar)
            configure()
        }
        self.padding = padding
        padDocument()
        document.orientations = orientations

        if let target = scrollerOffset.written(offset, orientations: orientations) {
            move(to: target)
        }
    }

    var scrollClearances = ScrollClearances()

    /// Keeps `clearance` clear: the document's first and last content scroll out from under what stands over it.
    func applyClearance(_ clearance: Clearance) {
        guard clearance != self.clearance else { return }
        self.clearance = clearance
        padDocument()
    }

    private func padDocument() {
        document.padding = SafeAreaArithmetic.padding(padding, keeping: clearance, direction: direction)
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        document.contentSize(width: width, height: height)
    }

    /// Measures WinUI's scroller in every pass, as every child is, with no room the way it scrolls: it measures its
    /// document without bound there itself, and asking for none it stands exactly where it is placed.
    /// Design: docs/design/platforms/winui/layout.md#scrolling
    override func measure(width: Double, height: Double) -> Size {
        let across = orientations.contains(.horizontal)
        let down = orientations.contains(.vertical)
        _ = outermost.measure(
            width: across ? 0 : (width.isFinite ? width : nil),
            height: down ? 0 : (height.isFinite ? height : nil))
        return super.measure(width: width, height: height)
    }

    /// What runs as the scroller moves, whoever moved it: a bottom view beside the page follows the rows going on.
    var standingChanged: (() -> Void)?

    /// Where the scroller stands and the farthest it stands, in DIPs.
    var standing: (offset: Point, reach: Point) { scroller.standing }

    /// The room the scroller last stood in; nil before its first arrangement.
    private var laidOutIn: Rect?

    /// Stands WinUI's scroller over the whole of the room, then an offset the tree wrote before there was one - or at
    /// its end still where it stood at its end as its room changed, a move of its own told as the user's is. Where it
    /// stood is the host's word, a move of the program's on its way included; WinUI tells the new reach once its own
    /// pass is over: it is the old one and what the room lost.
    /// Design: docs/design/platforms/winui/layout.md#the-programs-move
    override func arrange(in bounds: Rect) {
        let (before, was) = ((offset: offset, reach: scroller.standing.reach), laidOutIn)
        laidOutIn = bounds
        outermost.layout(bounds)
        if let target = scrollerOffset.laidOutNow() {
            move(to: target)
        } else if let was {
            let now = Point(
                x: max(0, before.reach.x + was.width - bounds.width), y: max(0, before.reach.y + was.height - bounds.height))
            if let end = ScrollArithmetic.keptAtEnd(before.offset, reach: before.reach, now: now) { scroller.move(to: end) }
        }
    }

    // MARK: - The user's movement

    /// The scroller's view changed: the program's move arriving, or the user's, joined to the moves before it until
    /// the display's next frame.
    private func scrolled(to standing: Point) {
        localEdgesChanged()
        standingChanged?()
        guard let moved = scrollerOffset.toolkitMoved(to: standing) else { return }
        userScroll.userMoved(from: moved.from, to: moved.to)
    }

    /// The user took hold of the scroller, or let go of it and left it to throw on.
    private func scrollerHeld(_ holding: Bool) {
        if holding {
            scrollerOffset.userTookHold()
            userScroll.holdBegan()
        } else {
            userScroll.holdEnded(rests: false)
        }
    }

    /// Whether the scroller needs the display's frames.
    var wantsFrames: Bool { userScroll.wantsFrames }

    /// One frame of the display: what the scroller has to say, said here and nowhere else.
    func frame(now: Double) {
        for report in userScroll.frame(now: now) {
            switch report {
            case .moved(let from, let to): onOffsetChanged?(from, to)
            case .rested: onScrollStopped?()
            }
        }
    }

    override func detach() {
        super.detach()
        onOffsetChanged = nil
        onScrollStopped = nil
        onFramesWanted = nil
        onRefreshPulled = nil
        scroller.detach()
        refresh?.detach()
    }

    /// The pull offered, or not, and its spinner showing as the element says: the scroller stands in WinUI's
    /// RefreshContainer while the pull is offered, and in the view itself while it is not.
    /// Design: docs/design/platforms/winui/layout.md#the-pull-to-refresh
    func applyRefresh<Realized>(_ values: ElementValues<Realized>) {
        let offered = values[RefreshElementContract.isRefreshEnabled] ?? false
        if offered, refresh == nil {
            let made = WinUIRefreshView()
            made.onPulled = { [weak self] in self?.onRefreshPulled?() ?? false }
            refresh = made
        }
        guard let refresh else { return }
        if offered != refresh.isOffered {
            if !offered { refresh.set(content: nil, refreshing: false) }
            setChildren([offered ? refresh : scroller])
            invalidateMeasurements()
        }
        if offered { refresh.set(content: scroller, refreshing: values[RefreshElementContract.isRefreshing] ?? false) }
    }

    // MARK: - WinUI's scroller

    private func configure() {
        scroller.set(
            content: document, orientations: orientations, verticalBar: bars.vertical, horizontalBar: bars.horizontal)
    }

    /// Moves the scroller to `target`, kept within what it reaches, as the program's move; one already there is
    /// left alone, as the scroller would say nothing of it.
    private func move(to target: Point) {
        let kept = ScrollArithmetic.kept(target, reach: scroller.standing.reach)
        guard scrollerOffset.programMoves(to: kept) else { return }
        scroller.move(to: kept)
    }
}
