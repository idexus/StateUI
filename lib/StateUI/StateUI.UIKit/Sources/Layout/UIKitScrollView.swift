// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A ScrollView: a StateUI layout holding UIKit's own scroll view around the document it moves. What the user does
/// to it is said on the display's frames, by the host layer's reading of it (`UserScroll`).
/// Design: docs/design/platforms/uikit/layout.md#scrolling
@MainActor
final class UIKitScrollView: UIKitLayoutView, UIScrollViewDelegate, UIKitRefreshing, UIKitPageScroller {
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

    let scroller: UIScrollView = UIKitEnteringScroller()
    private(set) lazy var refresh = UIKitRefresh(scroller)
    private let document = UIKitScrollDocument()

    /// Holds the content in a stack where the scroller was given more than one child.
    private let wrapper = UIKitStackView(orientation: .vertical)
    private var wraps = false

    /// Where the scroller stands as the host knows it, and the offset the tree writes (`ScrollerOffset`).
    private var scrollerOffset = ScrollerOffset()

    /// The direction its content is laid out in, the element's: the document and the stack holding several children
    /// take it.
    override var direction: LayoutDirection {
        didSet {
            document.direction = direction
            wrapper.direction = direction
        }
    }

    override init() {
        super.init()
        userScroll.onFramesWanted = { [weak self] in self?.onFramesWanted?() }
        scroller.delegate = self
        scroller.contentInsetAdjustmentBehavior = .never
        // A drag takes the keyboard down with the finger. Design: docs/design/types/keyboard.md#the-keyboard-down
        scroller.keyboardDismissMode = .interactive
        scroller.addSubview(document)
        addSubview(scroller)
        configure(vertical: .automatic, horizontal: .automatic)
    }

    /// The content: one child, or several stacked down.
    @discardableResult
    override func setItems(_ items: [UIKitLayoutChild]) -> Bool {
        if items.count > 1 { wraps = true }
        let changed = wraps ? wrapper.setItems(items) : document.setItems(items)
        if wraps { document.setItems([UIKitLayoutChild(view: wrapper)]) }
        forgetMeasurements()
        setNeedsLayout()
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
            setNeedsLayout()
        }
        configure(vertical: verticalBar, horizontal: horizontalBar)
        document.padding = padding
        document.orientations = orientations

        if let target = scrollerOffset.written(offset, orientations: orientations) {
            move(to: target)
        }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        document.contentSize(width: width, height: height)
    }

    /// Stands UIKit's scroll view over the whole of the room and the document in it, then an offset the tree wrote
    /// before there was one. A frame set again, the same, pulls a stretch past the edge back within reach.
    /// Design: docs/design/platforms/uikit/layout.md#scrolling
    override func arrange(in bounds: Rect) {
        let frame = CGRect(x: bounds.x, y: bounds.y, width: bounds.width, height: bounds.height)
        if scroller.frame != frame { scroller.frame = frame }
        let viewport = ScrollArithmetic.viewport(
            Size(width: bounds.width, height: bounds.height), keeping: kept.clearance)
        let size = document.documentSize(in: viewport)
        let documentSize = CGSize(width: size.width, height: size.height)
        if document.frame.size != documentSize { document.frame = CGRect(origin: .zero, size: documentSize) }
        if scroller.contentSize != documentSize { scroller.contentSize = documentSize }
        let turn = room.turned(to: Size(width: bounds.width, height: bounds.height), standing: kept.stands(scroller))
        if let target = scrollerOffset.laidOutNow() {
            move(to: target)
        } else if let end = turn?.end {
            scroller.contentOffset = native(of: end)
        }
    }

    /// The room its content scrolls in: one that shrank keeps a scroller at its end there.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    private var room = ScrollerRoom()

    /// What the scroller keeps clear on each edge - the bars a room's scroller reaches under - so its first and last
    /// content scroll out from under them; its offsets are counted from its first content clear of them.
    private let kept = UIKitScrollClearance()

    var scrollClearances = ScrollClearances()

    /// Keeps `clearance` clear, the scroller standing where the tree has it - or at its end still where it stood at
    /// its end, a move of its own told as the user's is (`ScrollArithmetic.keptAtEnd`).
    /// Design: docs/design/host/layout.md#a-scrollers-end
    func applyClearance(_ clearance: Clearance) {
        guard clearance != kept.clearance else { return }
        kept.keep(clearance, on: scroller) { move in ProgramWrite.perform(move) }
        setNeedsLayout()
    }

    /// The toolkit's offset for the scroller to stand at `offset`, counted from its first content kept clear.
    func native(of offset: Point) -> CGPoint {
        kept.native(of: offset)
    }

    /// Where the toolkit shows the scroller standing, counted from its first content clear of what it keeps clear.
    var toolkitStanding: Point {
        kept.standing(of: scroller)
    }

    // MARK: - The user's movement

    func scrollViewDidScroll(_ scroller: UIScrollView) {
        // A scroll moves whatever stands in the scroller, whoever moved it: a frame read under it is said again.
        laidOut?()
        scrollEdgesChanged()
        guard let moved = scrollerOffset.toolkitMoved(to: toolkitStanding) else { return }
        userScroll.userMoved(from: moved.from, to: moved.to)
    }

    func scrollViewWillBeginDragging(_ scroller: UIScrollView) {
        scrollerOffset.userTookHold()
        userScroll.holdBegan()
    }

    func scrollViewDidEndDragging(_ scroller: UIScrollView, willDecelerate decelerate: Bool) {
        userScroll.holdEnded(rests: !decelerate)
    }

    func scrollViewDidEndDecelerating(_ scroller: UIScrollView) {
        userScroll.rest()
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

    private func configure(vertical: ScrollIndicatorVisibility, horizontal: ScrollIndicatorVisibility) {
        scroller.isScrollEnabled = !orientations.isEmpty
        scroller.alwaysBounceVertical = orientations.contains(.vertical)
        scroller.alwaysBounceHorizontal = orientations.contains(.horizontal)
        scroller.showsVerticalScrollIndicator = vertical != .never && orientations != .horizontal
        scroller.showsHorizontalScrollIndicator = horizontal != .never && orientations != .vertical
    }

    /// Moves the scroller to `target`, kept within what it reaches, as the program's move.
    private func move(to target: Point) {
        let inset = scroller.contentInset
        let reach = Point(
            x: max(0, scroller.contentSize.width + inset.left + inset.right - scroller.bounds.width),
            y: max(0, scroller.contentSize.height + inset.top + inset.bottom - scroller.bounds.height))
        let kept = ScrollArithmetic.kept(target, reach: reach)
        guard scrollerOffset.programMoves(to: kept) else { return }
        let native = native(of: kept)
        ProgramWrite.perform { scroller.contentOffset = native }
    }
}
#endif
