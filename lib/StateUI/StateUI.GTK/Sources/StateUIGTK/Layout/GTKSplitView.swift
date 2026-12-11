// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class GTKSplitView: GTKLayoutView {
    let panes = GTKSplitDocument()
    let viewport = GTKScrollView()
    private var room: Rect?
    private var scrolls = true
    private var passesEmptySpace = false

    func passEmptySpace(_ value: Bool) {
        guard passesEmptySpace != value else { return }
        passesEmptySpace = value
        passesBeside = value
        panes.passesBeside = value
        invalidateMeasurements()
    }

    weak var split: SplitPresentation? {
        didSet {
            guard oldValue !== split else { return }
            split?.invalidate = { [weak self] in self?.refresh() }
            split?.viewportFrame = { [weak self] mount in
                guard let self, let pane = panes.viewports[mount] else { return nil }
                return SplitPaneFrame(slot: pane.viewport.placedFrame, contentOffset: pane.viewport.standing.offset,
                                      documentOffset: viewport.standing.offset)
            }
            invalidateMeasurements()
        }
    }

    /// A workspace's surface: a target taking its own tabs and group headers dragged over it - telling each its
    /// way - and nothing else of a drag.
    convenience init(takingParts: Void) {
        self.init()
        let formats = GTKDragAndDrop.partFormat.withCString { name -> OpaquePointer? in
            var names: [UnsafePointer<CChar>?] = [name]
            return gdk_content_formats_new(&names, 1)
        }
        guard let target = gtk_drop_target_async_new(formats, GDK_ACTION_MOVE) else { return }
        let over: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Double, Double, gpointer?) -> GdkDragAction = {
            _, _, x, y, data in
            MainActor.assumeIsolated { GTKSplitView.part(over: viewNumber(data), at: Point(x: x, y: y)) != nil }
                ? GDK_ACTION_MOVE : GdkDragAction(rawValue: 0)
        }
        for signal in ["drag-enter", "drag-motion"] {
            g_signal_connect_data(
                UnsafeMutableRawPointer(target), signal, unsafeBitCast(over, to: GCallback.self),
                UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        }
        let left: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, gpointer?) -> Void = { _, _, data in
            MainActor.assumeIsolated {
                guard let surface = GTKView.find(viewNumber(data)) else { return }
                if let part = GTKDragAndDrop.carried, part.belongs(to: surface.widget) { part.partLeft() }
            }
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(target), "drag-leave", unsafeBitCast(left, to: GCallback.self),
            UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        let dropped: @convention(c) (UnsafeMutableRawPointer?, OpaquePointer?, Double, Double, gpointer?) -> gboolean = {
            _, drop, x, y, data in
            let taken = MainActor.assumeIsolated { () -> Bool in
                guard let part = GTKSplitView.part(over: viewNumber(data), at: Point(x: x, y: y)) else { return false }
                part.partEnded(taken: true)
                return true
            }
            gdk_drop_finish(drop, taken ? GDK_ACTION_MOVE : GdkDragAction(rawValue: 0))
            return taken ? 1 : 0
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(target), "drop", unsafeBitCast(dropped, to: GCallback.self),
            UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        gtk_widget_add_controller(widget, target)
    }

    /// The part of the workspace numbered `surface` dragged over it, told to stand at `point` of its widget; nil for
    /// none of its own.
    static func part(over surface: Int64, at point: Point) -> GTKDragAndDrop? {
        guard let surface = GTKView.find(surface), let part = GTKDragAndDrop.carried, part.belongs(to: surface.widget)
        else { return nil }
        part.partMoved(to: point, over: surface.widget)
        return part
    }

    override init() {
        super.init()
        viewport.apply(orientations: .all, padding: Insets(0), verticalBar: .automatic, horizontalBar: .automatic, offset: nil)
        viewport.setItems([GTKLayoutChild(view: panes)])
        setChildren([viewport])
    }

    override var direction: LayoutDirection {
        didSet {
            viewport.direction = direction
            panes.direction = direction
        }
    }

    @discardableResult
    override func setItems(_ items: [GTKLayoutChild]) -> Bool {
        guard panes.setItems(items) else { return false }
        invalidateMeasurements()
        return true
    }

    override func forgetMeasurements() {
        super.forgetMeasurements()
        panes.forgetMeasurements()
        viewport.forgetMeasurements()
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        split?.size(width: width, height: height) ?? .zero
    }

    override func arrange(in bounds: Rect) {
        room = bounds
        layOutPanes(in: bounds)
        let needsScroller = !passesEmptySpace || panes.viewports.extent.width > bounds.width || panes.viewports.extent.height > bounds.height
        if scrolls != needsScroller {
            scrolls = needsScroller
            if scrolls {
                setChildren([viewport])
                viewport.setItems([GTKLayoutChild(view: panes)])
            } else {
                viewport.setItems([])
                setChildren([panes])
            }
        }
        if scrolls { viewport.layout(bounds) } else { panes.layout(bounds) }
    }

    private func refresh() {
        if let room { layOutPanes(in: room) }
        invalidateMeasurements()
    }

    private func layOutPanes(in bounds: Rect) {
        guard let split else { return }
        split.scrollerStanding = { ($0.gtk.view as? GTKPageScroller)?.standing }
        let frames = split.places(in: Rect(x: 0, y: 0, width: bounds.width, height: bounds.height))
        // A panel's content under its header keeps it clear, its padding measured with the panes, its header's edge
        // following its rows.
        // Design: docs/design/host/workspace.md#content-under-a-header
        split.handClearances({ scroller, clearance, follow in
            let view = scroller.gtk.view as? GTKPageScroller
            view?.keepClear(clearance)
            view?.standingChanged = follow
        }, layOut: { [weak self] in self?.refresh() })
        panes.present(frames, split: split)
    }
}

@MainActor
final class GTKSplitDocument: GTKTravelingLayout {
    let viewports = SplitViewports<GTKSplitPane>()

    override init() {
        super.init()
        places.isOverlay = { [weak self] mount in self?.viewports[mount] == nil }
    }

    override func keep(_ leaving: [(mount: UInt64, view: GTKView)], presented: [UInt64]) {
        super.keep(leaving.map { ($0.mount, viewports[$0.mount]?.viewport ?? $0.view) }, presented: presented)
    }

    @discardableResult
    override func setItems(_ items: [GTKLayoutChild]) -> Bool {
        viewports.keep(mounts: items.map(\.mount), exiting: keptMounts)
        let children = items.map { item in
            guard !(item.view is GTKSplitDividerView) else { return item }
            let pane = viewports.pane(for: item.mount, make: GTKSplitPane.init)
            pane.document.setItems([item])
            pane.isElementShown = item.isShown
            return GTKLayoutChild(view: pane.viewport, values: item.values, isShown: item.isShown,
                                       mount: item.mount, enter: item.enter)
        }
        return super.setItems(children)
    }

    func present(_ frames: [Rect?], split: SplitPresentation) {
        if viewports.present(frames: frames, from: split, mounts: items.map(\.mount),
                             pane: { $0.present($1) }, divider: { (items[$0].view as? GTKSplitDividerView)?.update() }) {
            invalidateMeasurements()
        }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size { viewports.extent }

    override func arrange(in bounds: Rect) {
        places.begin(width: bounds.width, height: bounds.height, underHand: viewports.underHand)
        viewports.arrange(mounts: items.map(\.mount), in: places) { place(items[$0], at: $1) }
    }
}
