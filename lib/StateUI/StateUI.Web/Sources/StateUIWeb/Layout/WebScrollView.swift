// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ScrollView: the browser's own scrolling over one document, never smaller than the view along the ways it
/// scrolls and as wide or tall as the view across them; what the user does with it reported on the display's
/// frames, and an offset the tree writes taken without coming back as the user's.
/// Design: docs/design/platforms/web/layout.md#scrolling
@MainActor
final class WebScrollView: WebLayoutView, FramedScroller {
    /// The user moved the document from one offset to another.
    var onOffsetChanged: (Point, Point) -> Void = { _, _ in }

    /// A movement of the user's came to rest.
    var onScrollStopped: () -> Void = {}

    /// The movement under way, and what it says on the display's frames.
    let userScroll = UserScroll()

    /// Where the document stands as the host knows it, the program's move on its way, and the offset the tree
    /// writes (`ScrollerOffset`).
    private var scrollerOffset = ScrollerOffset()

    /// The room its content scrolls in.
    var room = ScrollerRoom()

    /// Where the scroller stands, within its reach.
    var offset: Point { scrollerOffset.standing }

    init() {
        super.init(arrangement: .single)
        attribute("class", "stateui-scroller")
        listen("scroll") { [weak self] in self?.scrolled() }
        followSize { [weak self] in
            guard let self else { return }
            laidOut()
            WebScrollerPadding.keepTheEnd(of: self, in: &room)
            scrollEdgesChanged()
        }
        listen("pointerdown") { [weak self] in
            self?.scrollerOffset.userTookHold()
            self?.userScroll.holdBegan()
        }
        listen("pointerup") { [weak self] in self?.userScroll.holdEnded(rests: false) }
        listen("pointercancel") { [weak self] in self?.userScroll.holdEnded(rests: false) }
        apply(orientations: .vertical, bars: .automatic, offset: nil)
    }

    /// The ways the document scrolls, whether its bars show, and an offset the tree writes - down, with its bars, as
    /// it is made, before the tree says.
    func apply(orientations: Orientations, bars: ScrollIndicatorVisibility, offset: Point?) {
        let across = orientations.contains(.horizontal)
        let down = orientations.contains(.vertical)
        scrolls = (across, down)
        // Bars always shown stand whether or not there is anything to scroll to.
        let scrolls = bars == .visible ? "scroll" : "auto"
        style("overflow-x", across ? scrolls : "hidden")
        style("overflow-y", down ? scrolls : "hidden")
        // Its own ways it keeps to itself; across them the user's scrolling goes on to the scroller around it.
        style("overscroll-behavior-x", across ? "contain" : "auto")
        style("overscroll-behavior-y", down ? "contain" : "auto")
        padDocument()
        attribute("data-bars", bars == .never ? "never" : nil)
        if let target = scrollerOffset.written(offset, orientations: orientations) {
            move(to: target)
        }
    }

    /// The browser laid the scroller out: the offset written before, where one waits, is moved to now.
    private func laidOut() {
        guard WebRelay.isLaidOut(node) else { return }
        let initial = countsFromRight ? standing.offset : nil
        if let target = scrollerOffset.laidOutNow(startingAt: initial) { move(to: target) }
    }

    private var countsFromRight: Bool { isRightToLeft && scrolls.across }

    private var contentOffset: Point {
        countsFromRight ? standing.offset : WebRelay.scroll(of: node)
    }

    /// Moves the scroller to `target`. The browser stops it at the document's end: where it stopped is read at
    /// once, and the scroll event it raises later says that.
    /// Design: docs/design/host/layout.md#where-a-scroller-stands
    private func move(to target: Point) {
        guard scrollerOffset.programMoves(to: target) else { return }
        var browser = target
        if countsFromRight { browser.x -= WebElement.reach(self).x }
        WebRelay.scroll(node, to: browser)
        scrollerOffset.programLanded(at: contentOffset)
    }

    /// The element scrolled: the user's movement, unless it is the program's move arriving.
    private func scrolled() {
        scrollEdgesChanged()
        guard let moved = scrollerOffset.toolkitMoved(to: contentOffset) else { return }
        userScroll.userMoved(from: moved.from, to: moved.to)
    }

    var wantsFrames: Bool { userScroll.wantsFrames }

    func frame(now: Double) {
        for report in userScroll.frame(now: now) {
            switch report {
            case .moved(let from, let to): onOffsetChanged(from, to)
            case .rested: onScrollStopped()
            }
        }
    }

    // MARK: - What it keeps clear

    /// The author's padding, and what the scroller keeps clear of what stands over it (`keepClear`).
    private var padded = WebScrollerPadding()

    override func setPadding(_ padding: Insets?) {
        padded.authored = padding
        padDocument()
    }

    override func setDirection(_ direction: LayoutDirection) {
        super.setDirection(direction)
        padDocument(always: true)
    }

    var scrollClearances = ScrollClearances()

    /// What stands around its document and the tracks that hold it, as written last.
    private var written: (padded: WebScrollerPadding, rows: String, columns: String)?

    func applyClearance(_ clearance: Clearance) {
        padded.clearance = clearance
        padDocument()
    }

    /// Stands the document among what `padded` says, where anything is otherwise than it was - `always` as its
    /// direction turns. The document is at least its content and at least the view along the ways it scrolls: a track grows
    /// to its maximum only into room left over. Several children stand one below another.
    private func padDocument(always: Bool = false) {
        let rows = [scrolls.down ? "minmax(max-content, 1fr)" : "minmax(0, 1fr)"] + Array(repeating: "auto", count: max(0, children.count - 1))
        let next = (padded, rows.joined(separator: " "), scrolls.across ? "minmax(max-content, 1fr)" : "minmax(0, 1fr)")
        guard always || written.map({ $0 != next }) ?? true else { return }
        written = next
        WebScrollerPadding.keepingTheEnd(of: self) {
            super.setPadding(padded.authored)
            padded.writeTracks(on: self, rows: next.1, columns: next.2)
        }
    }

    override func setItems(
        _ items: [(view: WebDOMView, values: () -> LayoutValues)],
        travelers: [(mount: UInt64, enter: ((LayoutEntry) -> Void)?)] = [],
        leaving kept: [(mount: UInt64, view: WebDOMView)] = [], presented: [UInt64] = [],
        reading: [WebDOMView]? = nil
    ) {
        super.setItems(items, travelers: travelers, leaving: kept, presented: presented, reading: reading)
        padDocument()
        followTheDocument()
    }

    /// The document's views, each with what follows its size: rows coming and going move how far the scroller reaches,
    /// which no scroll tells.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    private var followed: [(view: WebDOMView, follower: Int)] = []

    /// A document moved into another holder outlives its scroller: it is followed no more.
    override func release() {
        for each in followed { each.view.stopFollowingSize(each.follower) }
        followed = []
        super.release()
    }

    private func followTheDocument() {
        guard !followed.map(\.view).elementsEqual(children, by: ===) else { return }
        for gone in followed where !children.contains(where: { $0 === gone.view }) { gone.view.stopFollowingSize(gone.follower) }
        followed = children.map { view in
            followed.first { $0.view === view } ?? (view, view.followSize { [weak self] in self?.scrollEdgesChanged() })
        }
        // The last row gone leaves nothing to tell its size.
        scrollEdgesChanged()
    }

    /// Each child stands in the document's column, in a row of its own, between the tracks kept clear.
    override func place(_ view: WebDOMView, _ values: LayoutValues) {
        super.place(view, values)
        let row = children.firstIndex { $0 === view } ?? 0
        view.style("grid-area", "\(row + 2) / 2")
    }
}
