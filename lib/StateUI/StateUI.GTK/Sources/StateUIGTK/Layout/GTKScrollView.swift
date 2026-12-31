// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ScrollView: a StateUI layout holding GTK's own scroller around the document it moves.
/// Design: docs/design/platforms/gtk/layout.md#scrolling
@MainActor
final class GTKScrollView: GTKLayoutView, InsetScroller {
    /// Says, on a display frame, where the user moved the scroller from and to.
    var onOffsetChanged: ((Point, Point) -> Void)?

    /// Says, on a display frame, that the user's movement came to rest.
    var onScrollStopped: (() -> Void)?

    /// Asks for the display's frames: the scroller moves, or has something to say.
    var onFramesWanted: (() -> Void)?

    private(set) var orientations = Orientations.vertical

    /// Where the scroller stands, as it last said.
    var offset: Point { scrollerOffset.standing }

    /// The user's movement, and its rest.
    private let userScroll = UserScroll()

    let scroller = GTKScrollerView()
    private let document = GTKScrollDocument()

    /// Holds the content in a stack where the scroller was given more than one child.
    private let wrapper = GTKStackView(orientation: .vertical)
    private var wraps = false

    /// Where the scroller stands as the host knows it, and the offset the tree writes (`ScrollerOffset`).
    private var scrollerOffset = ScrollerOffset()

    private var bars = (vertical: ScrollIndicatorVisibility.automatic, horizontal: ScrollIndicatorVisibility.automatic)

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

    /// The content: one child, or several stacked down.
    @discardableResult
    override func setItems(_ items: [GTKLayoutChild]) -> Bool {
        if items.count > 1 { wraps = true }

        var changed = false
        if wraps {
            changed = wrapper.setItems(items)
            changed = document.setItems([GTKLayoutChild(view: wrapper)]) || changed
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
        room.keepClear(clearance, from: scroller.standing)
        self.clearance = clearance
        padDocument()
    }

    /// The room its content scrolls in: what the room lost keeps it at its end, never content come at it.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    private var room = ScrollerRoom()

    private func padDocument() {
        document.padding = SafeAreaArithmetic.padding(padding, keeping: clearance, direction: direction)
    }

    /// Its content's size with the author's padding: what it keeps clear is its place's, never its size's.
    /// Design: docs/design/host/layout.md#scrolling
    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        ScrollArithmetic.contentSize(
            of: document.items.first, padding: padding, orientations: orientations, width: width, height: height)
    }

    /// Stands GTK's scroller over the whole of the room, then an offset the tree wrote before there was one - or at
    /// its end still where it stood at its end as its room changed, a move of its own told as the user's is.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    override func arrange(in bounds: Rect) {
        let before = scroller.standing
        scroller.layout(bounds)
        let turn = room.laidOut(in: Size(width: bounds.width, height: bounds.height), from: before)
        if let target = scrollerOffset.laidOutNow() {
            move(to: target)
        } else if let end = turn?.end {
            scroller.move(to: end)
        }
        // Rows come or gone move how far it reaches, which no scroll tells.
        scrollEdgesChanged()
    }

    // MARK: - The user's movement

    /// Where the scroller stands and the farthest it stands.
    var standing: (offset: Point, reach: Point) { scroller.standing }

    /// The scroller's view changed: the user's move, joined to the moves before it until the display's next frame;
    /// the program's own move is its write's echo.
    private func scrolled(to standing: Point) {
        scrollEdgesChanged()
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
        scroller.detach()
    }

    private func configure() {
        scroller.set(
            content: document, orientations: orientations, verticalBar: bars.vertical, horizontalBar: bars.horizontal)
    }

    /// Moves the scroller to `target`, kept within what it reaches, as the program's move.
    private func move(to target: Point) {
        let kept = ScrollArithmetic.kept(target, reach: scroller.standing.reach)
        guard scrollerOffset.programMoves(to: kept) else { return }
        ProgramWrite.perform { scroller.move(to: kept) }
    }
}
