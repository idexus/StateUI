// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A ScrollView: a StateUI layout holding Android's own scroller - a `ScrollView`, a `HorizontalScrollView`,
/// or the second inside the first for both - around the document it moves.
/// Design: docs/design/platforms/android/layout.md#scrolling
@MainActor
final class AndroidScrollView: AndroidLayoutView, AndroidRefreshing {
    /// Says, on a display frame, where the user moved the scroller from and to, in points.
    var onOffsetChanged: ((Point, Point) -> Void)?

    /// Says, on a display frame, that the user's movement came to rest.
    var onScrollStopped: (() -> Void)?

    /// Asks for the display's frames: the scroller moves, or has something to say.
    var onFramesWanted: (() -> Void)?

    private(set) var orientations = Orientations.vertical

    /// Where the scroller stands, in points, as it was last seen.
    var offset: Point { scrollerOffset.standing }

    /// The user's movement, and its rest.
    private let userScroll = UserScroll()

    private let document = AndroidScrollDocument()

    /// Holds the content in a stack where the scroller was given more than one child.
    private let wrapper = AndroidStackView(orientation: .vertical)
    private var wraps = false

    /// Android's scrollers, the outermost first; the last holds the document.
    private(set) var scrollers: [JavaObject] = []

    /// Where the scrollers stand as the host knows it, and the offset the tree writes (`ScrollerOffset`).
    private var scrollerOffset = ScrollerOffset()

    var onRefreshPulled: (() -> Bool)?

    /// The swipe to refresh the scrollers stand in, from the first time the pull is offered.
    private(set) var refresh: AndroidRefresh?

    /// The native scrollers scroll in the element's direction, not the activity's: one right to left starts at its
    /// end, one left to right at its first column. The document and the stack holding several children lay out in it.
    override var direction: LayoutDirection {
        didSet {
            guard direction != oldValue else { return }
            directScrollers()
            document.direction = direction
            wrapper.direction = direction
        }
    }

    private func directScrollers() {
        for scroller in scrollers {
            Java.call(scroller.reference, JavaAPI.setLayoutDirection, .int(direction == .rightToLeft ? 1 : 0))
        }
    }

    /// Cuts what it scrolls off at its edges, where every other StateUI layout draws past them.
    override init() {
        super.init()
        Java.call(reference, JavaAPI.setClipChildren, .bool(true))
        userScroll.onFramesWanted = { [weak self] in self?.onFramesWanted?() }
        build()
    }

    /// The content: one child, or several stacked down.
    @discardableResult
    override func setItems(_ items: [AndroidLayoutChild]) -> Bool {
        if items.count > 1 { wraps = true }

        var changed = false
        if wraps {
            changed = wrapper.setItems(items)
            changed = document.setItems([AndroidLayoutChild(view: wrapper)]) || changed
        } else {
            changed = document.setItems(items)
        }
        if changed { forgetMeasurements() }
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
        if orientations != self.orientations {
            self.orientations = orientations
            build()
        }
        document.padding = padding
        document.orientations = orientations

        for scroller in scrollers {
            Java.call(scroller.reference, JavaAPI.setVerticalScrollBarEnabled, .bool(verticalBar != .never))
            Java.call(scroller.reference, JavaAPI.setHorizontalScrollBarEnabled, .bool(horizontalBar != .never))
            Java.call(
                scroller.reference, JavaAPI.setScrollbarFadingEnabled,
                .bool(verticalBar != .visible && horizontalBar != .visible))
        }

        // Design: docs/design/host/layout.md#an-offset-the-tree-writes
        if let target = scrollerOffset.written(offset, orientations: orientations) {
            move(to: target)
        }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        document.contentSize(width: width, height: height)
    }

    /// Stands Android's scroller - in its swipe to refresh where it has one - over the whole of the room, then an
    /// offset the tree wrote before there was one.
    override func arrange(width: Int32, height: Int32) {
        guard let outer = refresh?.layout.reference ?? scrollers.first?.reference else { return }

        let (standing, before) = (standingOffset, reachBeforeClearance ?? reach)
        reachBeforeClearance = nil
        Java.call(
            outer, JavaAPI.measure,
            .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, width)),
            .int(AndroidViewConstants.spec(AndroidViewConstants.exactly, height)))
        Java.call(outer, JavaAPI.layout, .int(0), .int(0), .int(width), .int(height))
        if let target = scrollerOffset.laidOutNow() {
            move(to: target)
        } else if let end = ScrollArithmetic.keptAtEnd(standing, reach: before, now: reach) {
            // At its end still as its room shrinks or grows - a bottom view growing beside it: a move of its own,
            // told as the user's is. Design: docs/design/host/layout.md#a-bar-at-the-foot
            if let vertical { Java.call(vertical.reference, JavaAPI.scrollTo, .int(0), .int(pixels(end.y))) }
            if let horizontal { Java.call(horizontal.reference, JavaAPI.scrollTo, .int(pixels(end.x)), .int(0)) }
        }
    }

    /// The farthest Android's scrollers stand, in points: the content and what they keep clear, past their viewport.
    private var reach: Point {
        let points = { (object: jobject?, method: jmethodID) -> Double in
            object.map { Double(Java.callInt($0, method)) / self.density } ?? 0
        }
        let viewport = (vertical ?? horizontal)?.reference
        return Point(
            x: max(0, points(document.reference, JavaAPI.getWidth) + kept.left + kept.right
                - points(viewport, JavaAPI.getWidth)),
            y: max(0, points(document.reference, JavaAPI.getHeight) + kept.top + kept.bottom
                - points(viewport, JavaAPI.getHeight)))
    }

    var scrollClearances = ScrollClearances()

    /// What the scroller keeps clear on each edge, in points - what a page's scroller reaches under - so its first
    /// and last content scroll out from under it: Android's own padding, the content drawn through it, the offset
    /// counted from the first content clear as Android counts it.
    /// Design: docs/design/platforms/android/pages.md#the-safe-area
    func applyClearance(_ clearance: Clearance) {
        guard clearance != kept else { return }
        // The reach before the first change since the last layout: one at its end stays at its end as it is laid out.
        if reachBeforeClearance == nil { reachBeforeClearance = reach }
        kept = clearance
        writeClearance()
    }

    /// How far the scrollers reached before what they keep clear turned, until they are laid out again.
    private var reachBeforeClearance: Point?

    /// Pads each scroller clear of what it keeps clear, its padding drawn through.
    private func writeClearance() {
        let clearance = kept
        for scroller in scrollers {
            Java.call(scroller.reference, JavaAPI.setClipToPadding, .bool(false))
            let down = scroller === vertical
            let across = scroller === horizontal
            Java.call(
                scroller.reference, JavaAPI.setPadding,
                .int(across || !down ? pixels(clearance.left) : 0), .int(down ? pixels(clearance.top) : 0),
                .int(across || !down ? pixels(clearance.right) : 0), .int(down ? pixels(clearance.bottom) : 0))
        }
    }

    private var kept = Clearance.none

    // MARK: - The user's movement

    /// What runs as the scroller moves, whoever moved it: a bottom view beside the page follows the rows going on.
    var standingChanged: (() -> Void)?

    /// Where the scroller stands and the farthest it stands, in points.
    var standing: (offset: Point, reach: Point) { (standingOffset, reach) }

    /// Android moved the scroller: where to, joined to the moves before it until the display's next frame.
    func scrolled() {
        localEdgesChanged()
        standingChanged?()
        guard let moved = scrollerOffset.toolkitMoved(to: standingOffset) else { return }
        userScroll.userMoved(from: moved.from, to: moved.to)
    }

    /// A finger took hold of the scroller, or let go of it and left it to throw on.
    override func held(_ holding: Bool) {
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
    }

    // MARK: - Android's scrollers

    /// The scroller moving down, and the one moving across; nil where the orientations has none.
    private var vertical: JavaObject? { orientations == .horizontal ? nil : scrollers.first }
    private var horizontal: JavaObject? {
        orientations.contains(.horizontal) ? scrollers.last : nil
    }

    /// Where Android's scrollers stand, in points.
    var standingOffset: Point {
        Point(
            x: horizontal.map { Double(Java.callInt($0.reference, JavaAPI.getScrollX)) / density } ?? 0,
            y: vertical.map { Double(Java.callInt($0.reference, JavaAPI.getScrollY)) / density } ?? 0)
    }

    /// Moves Android's scrollers to `target` as the program's write; each keeps it within what it can reach, and
    /// says where it stopped.
    private func move(to target: Point) {
        guard scrollerOffset.programMoves(to: target) else { return }
        ProgramWrite.perform {
            if let vertical { Java.call(vertical.reference, JavaAPI.scrollTo, .int(0), .int(pixels(target.y))) }
            if let horizontal { Java.call(horizontal.reference, JavaAPI.scrollTo, .int(pixels(target.x)), .int(0)) }
        }
        scrollerOffset.programLanded(at: standingOffset)
    }

    /// The pull offered, or not, and its spinner showing as the element says: the scrollers stand in a swipe to
    /// refresh from the first time it is offered.
    func applyRefresh<Realized>(_ values: ElementValues<Realized>) {
        if refresh == nil, values[RefreshElementContract.isRefreshEnabled] == true {
            refresh = AndroidRefresh(number: number)
            holdOutermost()
        }
        refresh?.apply(values)
    }

    /// Stands the outermost scroller in the view, in the swipe to refresh where it has one.
    private func holdOutermost() {
        guard let outer = scrollers.first else { return }
        if let parent = Java.callObject(outer.reference, JavaAPI.getParent) {
            Java.call(parent, JavaAPI.removeView, .object(outer.reference))
            Java.release(local: parent)
        }
        guard let swipe = refresh?.layout.reference else {
            return Java.call(reference, JavaAPI.addView, .object(outer.reference), .int(-1), .int(-1))
        }
        Java.call(swipe, JavaAPI.addView, .object(outer.reference), .int(-1), .int(-1))
        guard let held = Java.callObject(swipe, JavaAPI.getParent) else {
            return Java.call(reference, JavaAPI.addView, .object(swipe), .int(-1), .int(-1))
        }
        Java.release(local: held)
    }

    /// Makes the scrollers the orientations asks for, each listened to, the document in the innermost.
    private func build() {
        if let swipe = refresh?.layout.reference, let old = scrollers.first {
            Java.call(swipe, JavaAPI.removeView, .object(old.reference))
        }
        Java.call(reference, JavaAPI.removeAllViews)
        if let parent = Java.callObject(document.reference, JavaAPI.getParent) {
            Java.call(parent, JavaAPI.removeView, .object(document.reference))
            Java.release(local: parent)
        }

        let kinds: [Bool] = switch orientations {
        case .horizontal: [false]
        case .all: [true, false]
        default: [true]
        }
        scrollers = kinds.map { downward in
            let scroller = downward
                ? Java.new(JavaAPI.scrollView, JavaAPI.newScrollView, .object(AndroidRuntime.context))
                : Java.new(JavaAPI.horizontalScrollView, JavaAPI.newHorizontalScrollView, .object(AndroidRuntime.context))
            Java.call(
                scroller.reference, downward ? JavaAPI.setFillViewport : JavaAPI.setHorizontalFillViewport, .bool(true))
            listen(on: scroller.reference, JavaAPI.setOnScrollChangeListener, JavaAPI.setOnTouchListener)
            return scroller
        }

        for (outer, inner) in zip(scrollers, scrollers.dropFirst()) {
            Java.call(outer.reference, JavaAPI.addView, .object(inner.reference), .int(-1), .int(-1))
        }
        Java.call(scrollers.last!.reference, JavaAPI.addView, .object(document.reference), .int(-1), .int(-1))
        holdOutermost()
        directScrollers()
        if kept != .none { writeClearance() }
        scrollerOffset = ScrollerOffset()
    }
}

extension AndroidScrollView: FramedScroller {}
