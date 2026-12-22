// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
import QuartzCore
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A native scroll surface: its document geometry, its offset reported on the
/// display's frames, and the moment it comes to rest. Where it rests is the
/// platform's - an application that wants it somewhere else writes the offset
/// when it hears it stop.
@MainActor
final class AppKitScrollView: NSScrollView, AppKitHidingContents, AppKitWidthConstrainedMeasuring,
    AppKitDirectedLayout, InsetScroller {
    override func accessibilityChildren() -> [Any]? {
        AppKitHiddenContents.children(of: self) { super.accessibilityChildren() }
    }
    var onOffsetChanged: ((NSPoint, NSPoint) -> Void)?
    var onScrollStopped: (() -> Void)?

    /// Asks for the display's frames: the scroller is moving or has something
    /// to say, and it says it only on a frame - see `frame(now:)`.
    var onFramesWanted: (() -> Void)?

    private(set) var orientations = Orientations.vertical
    private(set) var padding = Insets(0)
    private var verticalBarVisibility: Int32 = 0
    private var horizontalBarVisibility: Int32 = 0

    private let documentSurface = AppKitScrollDocumentView()

    /// The direction its content is laid out in, the element's: the document and the stack holding several children
    /// take it.
    var direction = LayoutDirection.leftToRight {
        didSet {
            guard direction != oldValue else { return }
            documentSurface.direction = direction
            stackWrapper.direction = direction
            needsLayout = true
        }
    }
    private let stackWrapper = AppKitStackView(orientation: .vertical)
    private var usesStackWrapper = false
    /// Where the scroller stands as the host knows it, and the offset the tree writes (`ScrollerOffset`).
    private var scrollerOffset = ScrollerOffset()
    private var gestureScroller: WheelScroller?

    /// The user's movement of this scroller, and its rest.
    private let userScroll = UserScroll()

    var offset: NSPoint { reachable(standing(contentView.bounds.origin)) }

    /// What the scroller keeps clear on each edge - the bars a page's scroller reaches under - so its first and last
    /// content scroll out from under them; its offsets are counted from its first content clear of them.
    private var clearance = Clearance.none

    var scrollClearances = ScrollClearances()

    /// Keeps `clearance` clear, the scroller standing where the tree has it - or at its end still where it stood at
    /// its end, a move of its own told as the user's is (`ScrollArithmetic.keptAtEnd`).
    /// Design: docs/design/host/layout.md#a-scrollers-end
    func applyClearance(_ clearance: Clearance) {
        guard clearance != self.clearance else { return }
        let (standing, before) = (offset, reach(keeping: self.clearance))
        self.clearance = clearance
        automaticallyAdjustsContentInsets = false
        contentInsets = NSEdgeInsets(top: clearance.top, left: clearance.left, bottom: clearance.bottom, right: clearance.right)
        scrollClip(to: standing)
        if let end = ScrollArithmetic.keptAtEnd(Point(standing), reach: before, now: reach(keeping: clearance)) {
            contentView.scroll(to: native(NSPoint(x: end.x, y: end.y)))
            reflectScrolledClipView(contentView)
        }
    }

    /// The room its content scrolls in: one that shrank keeps a scroller at its end there.
    /// Design: docs/design/host/layout.md#a-scrollers-end
    private var room = ScrollerRoom()

    /// The farthest the scroller stands keeping `clearance` clear: its content and the clearance past its viewport.
    private func reach(keeping clearance: Clearance) -> Point {
        let document = documentSurface.frame.size
        return Point(
            x: max(0, document.width + clearance.left + clearance.right - contentSize.width),
            y: max(0, document.height + clearance.top + clearance.bottom - contentSize.height))
    }

    /// Where the clip view at `origin` stands the scroller, counted from its first content kept clear.
    private func standing(_ origin: NSPoint) -> NSPoint {
        let point = SafeAreaArithmetic.offset(native: Point(x: origin.x, y: origin.y), clearance: clearance)
        return NSPoint(x: point.x, y: point.y)
    }

    /// The clip view's origin standing the scroller at `offset`.
    private func native(_ offset: NSPoint) -> NSPoint {
        let point = SafeAreaArithmetic.native(offset: Point(x: offset.x, y: offset.y), clearance: clearance)
        return NSPoint(x: point.x, y: point.y)
    }
    var usesStackWrapperForTesting: Bool { usesStackWrapper }
    var documentChildCountForTesting: Int {
        usesStackWrapper ? stackWrapper.items.count : (documentSurface.item == nil ? 0 : 1)
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        drawsBackground = false
        borderType = .noBorder
        // Design: docs/design/platforms/appkit/views.md#scroll-bars
        scrollerStyle = .overlay
        contentView.postsBoundsChangedNotifications = true
        documentView = documentSurface
        userScroll.onFramesWanted = { [weak self] in self?.onFramesWanted?() }

        // BORN IN ITS CONTRACT'S DEFAULT STATE. A registration applies on
        // CHANGE, so a scroller nothing describes would otherwise keep
        // AppKit's own resting state - no vertical scroller - where the
        // contract says a scroller scrolls vertically. Applied through the
        // same path, so the two can never drift apart.
        apply(
            orientations: Orientations.vertical.rawValue,
            padding: Insets(0),
            verticalBarVisibility: 0,
            horizontalBarVisibility: 0,
            offset: nil)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(clipBoundsChanged(_:)),
            name: NSView.boundsDidChangeNotification,
            object: contentView)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(willStartLiveScroll(_:)),
            name: NSScrollView.willStartLiveScrollNotification,
            object: self)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(didEndLiveScroll(_:)),
            name: NSScrollView.didEndLiveScrollNotification,
            object: self)
    }

    convenience init() {
        self.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AppKitScrollView is created in code")
    }

    func setItems(_ items: [AppKitLayoutChild]) {
        if items.count > 1 { usesStackWrapper = true }

        if usesStackWrapper {
            stackWrapper.setItems(items)
            documentSurface.item = AppKitLayoutChild(view: stackWrapper)
        } else {
            documentSurface.item = items.first
        }
    }

    func apply(
        orientations: Int32,
        padding: Insets,
        verticalBarVisibility: Int32,
        horizontalBarVisibility: Int32,
        offset: NSPoint?
    ) {
        self.orientations = Orientations(rawValue: orientations)
        self.padding = padding
        self.verticalBarVisibility = verticalBarVisibility
        self.horizontalBarVisibility = horizontalBarVisibility
        documentSurface.padding = padding
        documentSurface.orientations = self.orientations

        let allowsHorizontal = self.orientations.contains(.horizontal)
        let allowsVertical = self.orientations.contains(.vertical)
        hasHorizontalScroller = allowsHorizontal && horizontalBarVisibility != 2
        hasVerticalScroller = allowsVertical && verticalBarVisibility != 2
        autohidesScrollers = verticalBarVisibility != 1 && horizontalBarVisibility != 1

        // Design: docs/design/host/layout.md#an-offset-the-tree-writes
        if let target = scrollerOffset.written(offset.map { Point($0) }, orientations: self.orientations) {
            move(to: NSPoint(x: target.x, y: target.y))
        }
    }

    override var intrinsicContentSize: NSSize {
        fittingContentSize(width: nil)
    }

    /// The document's natural extent before the parent chooses a viewport.
    /// The scrolling axis may then be clipped, while the other axis keeps the
    /// measured size needed by rows such as a tab strip or a code block.
    func fittingContentSize(width availableWidth: CGFloat?) -> NSSize {
        fittingContentSize(width: availableWidth, height: nil)
    }

    func fittingContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        documentSurface.fittingContentSize(width: availableWidth, height: height)
    }

    /// The scroller's own box: its outline in a color and the shape it cuts what it shows to, on its layer - an
    /// oval's outline a shape over what it shows.
    /// Design: docs/design/platforms/appkit/views.md#a-layouts-own-box
    func setBox(stroke: MemberValue?, lineWidth: Double?, shape: MemberValue?) {
        boxShape = BoxArithmetic.outline(shape)
        let width = BoxArithmetic.outlineWidth(stroke: stroke, width: lineWidth)
        boxOutline = AppKitBrush(stroke).lineColor.flatMap { width > 0 ? ($0.cgColor, CGFloat(width)) : nil }
        paintBox()
    }

    /// The color the scroller paints behind what it shows; nil for none.
    var boxBackground: NSColor? {
        didSet { paintBox() }
    }

    private var boxShape = BoxShape.rectangle
    private var boxOutline: (color: CGColor, width: CGFloat)?
    private var ovalOutline: CAShapeLayer?

    // AppKit repaints a scroller's layer as it displays it, its color and outline cleared: the box is put back
    // each time.
    override func updateLayer() {
        super.updateLayer()
        paintBox()
    }

    private func paintBox() {
        wantsLayer = true
        guard let layer else { return }
        layer.backgroundColor = boxBackground?.cgColor
        let oval = boxShape == .ellipse
        layer.borderColor = oval ? nil : boxOutline?.color
        layer.borderWidth = oval ? 0 : boxOutline?.width ?? 0
        cutToShape()
    }

    private func cutToShape() {
        guard let layer else { return }
        layer.masksToBounds = true
        boxShape.cut(layer)
        outlineOval(on: layer)
    }

    /// An oval's outline, which a layer's border under the oval's mask would show only as slivers: a shape over
    /// what the scroller shows, inside its edge.
    private func outlineOval(on layer: CALayer) {
        guard boxShape == .ellipse, let outline = boxOutline else {
            ovalOutline?.removeFromSuperlayer()
            ovalOutline = nil
            return
        }
        let line = ovalOutline ?? CAShapeLayer()
        if ovalOutline == nil {
            line.zPosition = 1
            line.fillColor = nil
            layer.addSublayer(line)
            ovalOutline = line
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.frame = layer.bounds
        line.path = CGPath(
            ellipseIn: layer.bounds.insetBy(dx: outline.width / 2, dy: outline.width / 2), transform: nil)
        line.strokeColor = outline.color
        line.lineWidth = outline.width
        CATransaction.commit()
    }

    override func layout() {
        super.layout()
        cutToShape()
        documentSurface.arrange(in: NSSize(ScrollArithmetic.viewport(
            Size(width: contentSize.width, height: contentSize.height), keeping: clearance)))
        super.layout()

        let turn = room.turned(
            to: Size(width: contentSize.width, height: contentSize.height),
            standing: (Point(standing(contentView.bounds.origin)), reach(keeping: clearance)))
        if let target = scrollerOffset.laidOutNow() {
            move(to: NSPoint(x: target.x, y: target.y))
        } else if let end = turn?.end, !userScroll.isMoving {
            contentView.scroll(to: native(NSPoint(x: end.x, y: end.y)))
            reflectScrolledClipView(contentView)
        } else if !userScroll.isMoving, reachable(normalized(standing(contentView.bounds.origin)))
            != standing(contentView.bounds.origin) {
            // Only a scroller the content left off its reach: a move stops a throw and cuts the stretch past an edge.
            scrollClip(to: reachable(normalized(standing(contentView.bounds.origin))))
        }
        scrollEdgesChanged()
    }

    override func scrollWheel(with event: NSEvent) {
        if wheelScroller(for: event) == .enclosing {
            // What the scroller leaves goes on to a hand above it, then to the scroller that holds it.
            if AppKitHandScroll.offered(event, over: superview) { return }
            if let enclosingScroller = enclosingScrollView {
                enclosingScroller.scrollWheel(with: event)
                return
            }
        }

        super.scrollWheel(with: event)
    }

    private enum WheelScroller { case own, enclosing }

    /// A one-axis viewport owns gestures along that axis. A dominant gesture
    /// along its disabled axis belongs to the nearest enclosing viewport, so a
    /// horizontal strip does not interrupt its vertical page.
    ///
    /// A wheel click decides alone. A trackpad gesture is decided once, by
    /// its first moving event, and keeps that viewport through its end and
    /// its momentum, which carry no direction of their own: the viewport that
    /// sees a gesture begin is the one that sees it end and settles.
    private func wheelScroller(for event: NSEvent) -> WheelScroller {
        guard !event.phase.isEmpty || !event.momentumPhase.isEmpty else {
            gestureScroller = nil
            return scroller(followingDirectionOf: event) ?? .own
        }
        if event.phase.contains(.mayBegin) || event.phase.contains(.began) {
            gestureScroller = nil
        }
        if gestureScroller == nil {
            gestureScroller = scroller(followingDirectionOf: event)
        }
        return gestureScroller ?? .own
    }

    private func scroller(followingDirectionOf event: NSEvent) -> WheelScroller? {
        if orientations.isEmpty { return .enclosing }
        let horizontal = abs(event.scrollingDeltaX)
        let vertical = abs(event.scrollingDeltaY)
        guard max(horizontal, vertical) > 0.000_001 else { return nil }

        let handsOver = switch orientations {
        case .horizontal:
            !event.modifierFlags.contains(.shift) && vertical > horizontal
        case .vertical:
            horizontal > vertical
        default:
            false
        }
        return handsOver ? .enclosing : .own
    }

    @objc private func willStartLiveScroll(_ notification: Notification) {
        scrollerOffset.userTookHold()
        userScroll.holdBegan()
    }

    /// A live scroll ends when the movement it began has run out.
    @objc private func didEndLiveScroll(_ notification: Notification) {
        userScroll.holdEnded(rests: true)
    }

    /// Where the scroller stands and the farthest it stands, counted from its first content kept clear.
    var standing: (offset: Point, reach: Point) {
        (Point(offset), reach(keeping: clearance))
    }

    /// The clip view moved: the user's move, told where it stands first - the report runs the render that writes
    /// the state back, and that write is told apart from an application's by where the scroller already stands.
    @objc private func clipBoundsChanged(_ notification: Notification) {
        scrollEdgesChanged()
        guard let moved = scrollerOffset.toolkitMoved(to: Point(offset)) else { return }
        userScroll.userMoved(from: moved.from, to: moved.to)
    }

    /// How many times something other than the user moved the scroller.
    private(set) var programmaticMovesForTesting = 0

    /// Moves the scroller to `requested`, kept within what it reaches, as the program's move.
    private func move(to requested: NSPoint) {
        let target = reachable(normalized(requested))
        guard scrollerOffset.programMoves(to: Point(target)) else { return }
        scrollClip(to: target)
    }

    /// Scrolls the clip view to `target` as the program's write.
    private func scrollClip(to target: NSPoint) {
        programmaticMovesForTesting += 1
        ProgramWrite.perform {
            contentView.scroll(to: native(target))
            reflectScrolledClipView(contentView)
        }
        scrollerOffset.programLanded(at: Point(offset))
    }

    /// Whether the scroller needs the display's frames: it is moving, or it
    /// has something to say.
    var wantsFrames: Bool { userScroll.wantsFrames }

    /// One frame of the display's clock. What the scroller has to say is said
    /// here and nowhere else, in order: where it went, and that it came to
    /// rest.
    func frame(now: Double) {
        for report in userScroll.frame(now: now) {
            switch report {
            case .moved(let from, let to):
                onOffsetChanged?(NSPoint(x: from.x, y: from.y), NSPoint(x: to.x, y: to.y))
            case .rested:
                onScrollStopped?()
            }
        }
    }

    private func normalized(_ point: NSPoint) -> NSPoint {
        return NSPoint(
            x: orientations.contains(.horizontal) ? point.x : 0, y: orientations.contains(.vertical) ? point.y : 0)
    }

    private func reachable(_ point: NSPoint) -> NSPoint {
        let documentSize = documentSurface.frame.size
        return NSPoint(
            x: Self.reachable(
                point.x, content: documentSize.width + clearance.left + clearance.right, viewport: contentSize.width),
            y: Self.reachable(
                point.y, content: documentSize.height + clearance.top + clearance.bottom, viewport: contentSize.height))
    }

    /// An offset inside measured content. Before either extent is known only
    /// the leading edge can be enforced without discarding a pending offset.
    private static func reachable(_ offset: CGFloat, content: CGFloat, viewport: CGFloat) -> CGFloat {
        let leading = max(0, offset.isFinite ? offset : 0)
        guard content.isFinite, viewport.isFinite, content > 0, viewport > 0 else {
            return leading
        }
        return min(leading, max(0, content - viewport))
    }

    func beginMovementForTesting() {
        userScroll.begin()
    }

    func moveAsUserForTesting(to point: NSPoint) {
        contentView.scroll(to: native(reachable(normalized(point))))
        reflectScrolledClipView(contentView)
    }

    func restForTesting() {
        userScroll.rest()
    }
}

@MainActor
private final class AppKitScrollDocumentView: NSView, AppKitMeasurementCaching {
    let measurements = MeasurementCache()
    var item: AppKitLayoutChild? {
        didSet {
            guard !AppKitLayoutChild.sameArrangement(oldValue, item) else { return }
            replaceSubviews(with: item.map { [$0.view] } ?? [])
            invalidateMeasurements()
        }
    }
    var padding = Insets(0) {
        didSet { if padding != oldValue { invalidateMeasurements() } }
    }
    var orientations = Orientations.vertical {
        didSet { if orientations != oldValue { invalidateMeasurements() } }
    }
    var direction = LayoutDirection.leftToRight

    override var isFlipped: Bool { true }

    func fittingContentSize(width availableWidth: CGFloat?) -> NSSize {
        fittingContentSize(width: availableWidth, height: nil)
    }

    func fittingContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        measurements.size(offering: availableWidth, height: height) {
            measuredContentSize(width: availableWidth, height: height)
        }
    }

    private func measuredContentSize(width availableWidth: CGFloat?, height: CGFloat?) -> NSSize {
        NSSize(ScrollArithmetic.contentSize(
            of: item, padding: padding, orientations: orientations,
            width: availableWidth.map(Double.init), height: height.map(Double.init)))
    }

    func arrange(in viewport: NSSize) {
        guard let item else {
            frame.size = viewport
            return
        }

        let arranged = ScrollArithmetic.arrange(
            item, padding: padding, orientations: orientations, in: Size(viewport), direction: direction)
        frame = NSRect(origin: .zero, size: NSSize(arranged.document))
        item.view.frame = NSRect(placed: arranged.place)
        item.view.needsLayout = true
    }
}

extension AppKitScrollView: FramedScroller {}

#endif
