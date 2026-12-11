// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class AppKitSplitView: AppKitTravelingLayout, AppKitWidthConstrainedMeasuring, AppKitMeasurementCaching {
    let measurements = MeasurementCache()
    private let viewport = AppKitSplitViewport()
    private let panes = SplitViewports<AppKitSplitViewport>()
    private var items: [AppKitLayoutChild] = []
    var drawingSurface: NSView { viewport.content }
    weak var split: SplitPresentation?
    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        places.isOverlay = { [weak self] mount in self?.panes[mount] == nil }
        addSubview(viewport)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func setItems(_ items: [AppKitLayoutChild], presenting: [NSView], split: SplitPresentation) {
        self.split = split
        split.viewportFrame = { [weak self] mount in
            guard let self, let pane = panes[mount] else { return nil }
            return SplitPaneFrame(slot: pane.placedFrame, contentOffset: pane.offset, documentOffset: viewport.offset)
        }
        split.invalidate = { [weak self] in
            self?.needsLayout = true
            self?.layoutSubtreeIfNeeded()
        }
        self.items = items
        panes.keep(mounts: items.map(\.mount), exiting: Array(keptMounts.values))
        let mounted = Dictionary(uniqueKeysWithValues: items.map { (ObjectIdentifier($0.view), $0.mount) })
        presented = presenting
        for view in presenting {
            let id = ObjectIdentifier(view)
            guard !(view is AppKitSplitDivider), let mount = mounted[id] ?? keptMounts[id] else { continue }
            let pane = panes.pane(for: mount) { AppKitSplitViewport() }
            pane.isLeaving = keptMounts[id] != nil
            pane.content.replaceSubviews(with: [view])
        }
        orderChildren()
        invalidateMeasurements()
        needsLayout = true
    }

    override func orderChildren() {
        let ordered = viewsInDrawingOrder(of: items, placedBy: []) { view, mount in panes[mount] ?? view }
        drawingSurface.replaceSubviews(with: ordered)
    }

    override var intrinsicContentSize: NSSize { fittingContentSize(width: nil) }

    /// A workspace's surface: it takes its own tabs and group headers dragged over it, and nothing else of a drag.
    convenience init(takingParts: Void) {
        self.init(frame: .zero)
        registerForDraggedTypes([.workspacePart])
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation { takes(sender) }

    override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation { takes(sender) }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool { !takes(sender).isEmpty }

    /// A part of this workspace is moved within it; a part of another workspace is no drop here.
    private func takes(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard let source = (sender.draggingSource as? AppKitDragSource)?.view, source.isDescendant(of: self) else { return [] }
        return .move
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let hit = super.hitTest(point) else { return nil }
        if passesBesideChildren, let pane = (hit as? AppKitSplitViewport) ?? (hit.enclosingScrollView as? AppKitSplitViewport),
           hit === pane || hit === pane.content || hit === pane.contentView,
           !pane.hasHorizontalScroller && !pane.hasVerticalScroller { return nil }
        return hit
    }

    func fittingContentSize(width: CGFloat?) -> NSSize { fittingContentSize(width: width, height: nil) }

    func fittingContentSize(width: CGFloat?, height: CGFloat?) -> NSSize {
        measurements.size(offering: width, height: height) {
            NSSize(split?.size(width: width.map(Double.init), height: height.map(Double.init)) ?? .zero)
        }
    }

    override func layout() {
        super.layout()
        guard let split else { return }
        split.scrollerStanding = { ($0.appKit.view as? AppKitPageScroller)?.standing }
        viewport.frame = bounds
        let room = arrangementBounds.placed
        let frames = split.places(in: room)
        viewport.resizeDocument(to: split.extent)
        beginArrangement(underHand: split.isResizing)
        for (index, item) in items.enumerated() where frames.indices.contains(index) {
            if let handle = item.view as? AppKitSplitDivider {
                handle.refresh()
                let frame = frames[index] ?? .zero
                place(item, at: NSRect(placed: frame))
            } else if let pane = panes[item.mount] {
                guard let frame = frames[index], let slot = split.slots[index] else {
                    pane.isHidden = true
                    places.hide(mount: item.mount)
                    continue
                }
                pane.isHidden = false
                let visible = SplitPanePlacement.viewport(in: slot, showing: frame)
                let local = SplitPanePlacement(slot: visible, child: frame)
                let oldOffset = pane.offset
                places.place(pane, mount: item.mount, at: visible, values: item.values, natural: { item.size(offered: nil) }, enter: item.enter)
                pane.resizeDocument(to: local.extent)
                if let placed = item.placed { placed.placedFrame = local.content }
                else { item.view.frame = NSRect(placed: local.content) }
                pane.follow(local, from: oldOffset)
            }
        }
        // A panel's content under its header keeps it clear, its header's edge following its rows.
        // Design: docs/design/host/workspace.md#content-under-a-header
        split.handClearances({ scroller, clearance, follow in
            let view = scroller.appKit.view as? AppKitPageScroller
            view?.keepClear(clearance)
            view?.standingChanged = follow
        }, layOut: { [weak self] in self?.needsLayout = true })
    }
}

@MainActor
private final class AppKitSplitViewport: NSScrollView, PlacedView {
    private final class Document: NSView { override var isFlipped: Bool { true } }
    let content: NSView = Document()
    var isLeaving = false {
        didSet {
            if oldValue != isLeaving { setAccessibilityChildren(isLeaving ? [] : nil) }
        }
    }
    private var alignmentOffset: Point?
    var offset: Point { Point(x: contentView.bounds.minX, y: contentView.bounds.minY) }
    var placedFrame: Rect {
        get { frame.placed }
        set { frame = NSRect(placed: newValue) }
    }

    init() {
        super.init(frame: .zero)
        drawsBackground = false
        scrollerStyle = .overlay
        autohidesScrollers = true
        documentView = content
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { isLeaving ? nil : super.hitTest(point) }

    func resizeDocument(to size: Size) {
        hasHorizontalScroller = size.width > bounds.width
        hasVerticalScroller = size.height > bounds.height
        let scrolls = hasHorizontalScroller || hasVerticalScroller
        clipsToBounds = scrolls
        contentView.clipsToBounds = scrolls
        content.clipsToBounds = scrolls
        let needed = NSSize(width: max(size.width, bounds.width), height: max(size.height, bounds.height))
        if content.frame.size != needed { content.setFrameSize(needed) }
    }

    func follow(_ placement: SplitPanePlacement, from origin: Point) {
        guard alignmentOffset != placement.offset else { return }
        let target = placement.offset(following: origin, from: alignmentOffset)
        var requested = contentView.bounds
        requested.origin = NSPoint(x: target.x, y: target.y)
        contentView.scroll(to: contentView.constrainBoundsRect(requested).origin)
        reflectScrolledClipView(contentView)
        alignmentOffset = placement.offset
    }

    override func scrollWheel(with event: NSEvent) {
        if hasHorizontalScroller || hasVerticalScroller { super.scrollWheel(with: event) }
        else { nextResponder?.scrollWheel(with: event) }
    }
}
#endif
