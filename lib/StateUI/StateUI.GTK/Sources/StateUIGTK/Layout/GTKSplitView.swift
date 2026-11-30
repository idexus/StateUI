// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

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
        let frames = split.places(in: Rect(x: 0, y: 0, width: bounds.width, height: bounds.height))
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
            pane.viewport.setShown(item.isShown)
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
        for (item, frame) in zip(items, viewports.frames) {
            if let frame { place(item, at: frame) }
        }
    }
}
