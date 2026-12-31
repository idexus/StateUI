// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIWinUI

@MainActor
final class WinUISplitView: WinUILayoutView {
    let panes = WinUISplitDocument()
    let viewport = WinUIScrollView()
    private var room: Rect?
    /// Whether the panes overflow the split, which scrolls them in its own viewport.
    private(set) var scrolls = false

    weak var split: SplitPresentation? {
        didSet {
            guard oldValue !== split else { return }
            split?.invalidate = { [weak self] in self?.refresh() }
            split?.viewportFrame = { [weak self] mount in
                guard let self, let pane = panes.viewports[mount] else { return nil }
                return SplitPaneFrame(slot: pane.viewport.placedFrame, contentOffset: pane.viewport.standingOffset,
                                      documentOffset: viewport.standing.offset)
            }
            invalidateMeasurements()
        }
    }


    override init() {
        super.init()
        viewport.apply(orientations: .all, padding: Insets(0), verticalBar: .automatic, horizontalBar: .automatic, offset: nil)
        setChildren([panes])
        panes.placingLayout = self
    }

    override var direction: LayoutDirection {
        didSet {
            viewport.direction = direction
            panes.direction = direction
        }
    }

    @discardableResult
    override func setItems(_ items: [WinUILayoutChild]) -> Bool {
        guard panes.setItems(items) else { return false }
        invalidateMeasurements()
        return true
    }

    override func forgetMeasurements() {
        super.forgetMeasurements()
        panes.forgetMeasurements()
        viewport.forgetMeasurements()
    }

    override func invalidateMeasurements() {
        super.invalidateMeasurements()
        invalidateArrange()
    }

    /// Letting a press through, the split lets one through its scrollers too - its own and each pane's - where their
    /// content leaves them empty.
    /// Design: docs/design/platforms/winui/input.md#a-layouts-empty-space
    override func emptySpaceChanged() {
        super.emptySpaceChanged()
        viewport.letPressesThrough(letsEmptySpaceThrough)
        panes.letsPressesThrough = letsEmptySpaceThrough
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        split?.size(width: width, height: height) ?? .zero
    }

    override func arrange(in bounds: Rect) {
        room = bounds
        layOutPanes(in: bounds)
        let needed = panes.viewports.extent.width > bounds.width || panes.viewports.extent.height > bounds.height
        if needed != scrolls {
            scrolls = needed
            if needed {
                setChildren([viewport])
                viewport.setItems([WinUILayoutChild(view: panes)])
            } else {
                viewport.setItems([])
                setChildren([panes])
                panes.placingLayout = self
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
final class WinUISplitDocument: WinUITravelingLayout {
    let viewports = SplitViewports<WinUISplitPane>()

    /// Whether a press where the panes' scrollers leave them empty reaches what stands beneath the split.
    var letsPressesThrough = false {
        didSet { for item in items { viewports[item.mount]?.letsPressesThrough = letsPressesThrough } }
    }

    override func invalidateMeasurements() {
        super.invalidateMeasurements()
        invalidateArrange()
    }

    override init() {
        super.init()
        places.isOverlay = { [weak self] mount in self?.viewports[mount] == nil }
    }

    override func keep(_ leaving: [(mount: UInt64, view: WinUIView)], presented: [UInt64]) {
        super.keep(leaving.map { ($0.mount, viewports[$0.mount]?.viewport ?? $0.view) }, presented: presented)
    }

    @discardableResult
    override func setItems(_ items: [WinUILayoutChild]) -> Bool {
        viewports.keep(mounts: items.map(\.mount), exiting: keptMounts)
        let children = items.map { item in
            guard !(item.view is WinUISplitDividerView) else { return item }
            let pane = viewports.pane(for: item.mount, make: WinUISplitPane.init)
            pane.letsPressesThrough = letsPressesThrough
            pane.document.setItems([item])
            pane.isElementShown = item.isShown
            return WinUILayoutChild(view: pane.viewport, values: item.values, isShown: item.isShown,
                                       mount: item.mount, enter: item.enter)
        }
        return super.setItems(children)
    }

    func present(_ frames: [Rect?], split: SplitPresentation) {
        if viewports.present(frames: frames, from: split, mounts: items.map(\.mount),
                             pane: { $0.present($1) }, divider: { (items[$0].view as? WinUISplitDividerView)?.update() }) {
            invalidateMeasurements()
        }
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size { viewports.extent }

    override func arrange(in bounds: Rect) {
        places.begin(width: bounds.width, height: bounds.height, underHand: viewports.underHand)
        viewports.arrange(mounts: items.map(\.mount), in: places) { place(items[$0], at: $1) }
    }
}
