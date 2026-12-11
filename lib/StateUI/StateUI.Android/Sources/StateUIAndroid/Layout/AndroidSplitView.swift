// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

@MainActor
final class AndroidSplitView: AndroidLayoutView {
    let panes = AndroidSplitDocument()
    let viewport = AndroidScrollView()
    private var room: Rect?
    private var scrolls = true

    func passEmptySpace(_ value: Bool) {
        setLetsInputThrough(value)
    }

    weak var split: SplitPresentation? {
        didSet {
            guard oldValue !== split else { return }
            split?.touchInput = true
            split?.onScreenKeyboardStands = { AndroidRuntime.shared?.keyboardStands ?? false }
            split?.invalidate = { [weak self] in self?.refresh() }
            split?.viewportFrame = { [weak self] mount in
                guard let self, let pane = panes.viewports[mount] else { return nil }
                return SplitPaneFrame(slot: pane.viewport.placedFrame, contentOffset: pane.viewport.standingOffset,
                                      documentOffset: viewport.standingOffset)
            }
            invalidateMeasurements()
        }
    }

    /// A workspace's surface: it takes its own tabs and group headers dragged over it, telling each where it stands,
    /// and nothing else of a drag.
    convenience init(takingParts: Void) {
        self.init()
        Java.frame { Java.callStatic(JavaAPI.drags, JavaAPI.takeParts, .object(reference)) }
    }

    override init() {
        super.init()
        panes.setLetsInputThrough(true)
        viewport.apply(orientations: .all, padding: Insets(0), verticalBar: .automatic, horizontalBar: .automatic, offset: nil)
        viewport.setItems([AndroidLayoutChild(view: panes)])
        setChildren([viewport])
    }

    override var direction: LayoutDirection {
        didSet {
            viewport.direction = direction
            panes.direction = direction
        }
    }

    @discardableResult
    override func setItems(_ items: [AndroidLayoutChild]) -> Bool {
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
        let needsScroller = panes.viewports.extent.width > bounds.width || panes.viewports.extent.height > bounds.height
        if scrolls != needsScroller {
            scrolls = needsScroller
            if scrolls {
                setChildren([viewport])
                viewport.setItems([AndroidLayoutChild(view: panes)])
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
        split.scrollerStanding = { ($0.android.view as? AndroidPageScroller)?.standing }
        let frames = split.places(in: Rect(x: 0, y: 0, width: bounds.width, height: bounds.height))
        panes.present(frames, split: split)
        // A panel's content under its header keeps it clear, its header's edge following its rows.
        // Design: docs/design/host/workspace.md#content-under-a-header
        split.handClearances({ scroller, clearance, follow in
            let view = scroller.android.view as? AndroidPageScroller
            view?.keepClear(clearance)
            view?.standingChanged = follow
        }, layOut: { [weak self] in self?.refresh() })
    }
}

@MainActor
final class AndroidSplitDocument: AndroidTravelingLayout {
    let viewports = SplitViewports<AndroidSplitPane>()

    override init() {
        super.init()
        places.isOverlay = { [weak self] mount in self?.viewports[mount] == nil }
    }

    override func keep(_ leaving: [(mount: UInt64, view: AndroidView)], presented: [UInt64]) {
        super.keep(leaving.map { ($0.mount, viewports[$0.mount]?.viewport ?? $0.view) }, presented: presented)
    }

    @discardableResult
    override func setItems(_ items: [AndroidLayoutChild]) -> Bool {
        viewports.keep(mounts: items.map(\.mount), exiting: keptMounts)
        let children = items.map { item in
            guard !(item.view is AndroidSplitDividerView) else { return item }
            let pane = viewports.pane(for: item.mount, make: AndroidSplitPane.init)
            pane.document.setItems([item])
            pane.isElementShown = item.isShown
            return AndroidLayoutChild(view: pane.viewport, values: item.values, isShown: item.isShown,
                                       mount: item.mount, enter: item.enter)
        }
        return super.setItems(children)
    }

    func present(_ frames: [Rect?], split: SplitPresentation) {
        if viewports.present(frames: frames, from: split, mounts: items.map(\.mount),
                             pane: { $0.present($1) }, divider: { (items[$0].view as? AndroidSplitDividerView)?.update() }) {
            invalidateMeasurements()
        }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size { viewports.extent }

    override func arrange(in bounds: Rect) {
        places.begin(width: bounds.width, height: bounds.height, underHand: viewports.underHand)
        viewports.arrange(mounts: items.map(\.mount), in: places) { place(items[$0], at: $1) }
    }
}
