// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page: its content under its title where the window heads it; its bar at its foot beneath the content, beside it as
/// Windows' bars stand (`FootBarPlace`). The foot shares the inset's acrylic while rows continue beyond it.
/// Design: docs/design/platforms/winui/pages.md#a-pages-view
@MainActor
final class WinUIPageView: WinUISingleChildView {
    private weak var page: MountedElement?

    private let topLine = WinUISeparatorView.separator()
    private var foot: (bar: WinUIBottomToolbarView, ground: WinUIInsetGround)?

    /// The page's bar at its foot; nil while it holds no action.
    var toolbar: WinUIBottomToolbarView? { foot?.bar }

    /// The view of `page`; of none, a page's alone.
    init(page: MountedElement? = nil) {
        self.page = page
        super.init()
        show(page?.barEdges ?? [:])
    }

    /// The page owns the line at its head and the material and line at its foot.
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func show(_ edges: [RoomSide: BarEdge]) {
        topLine.setShown(edges[.top]?.holdsLine == true)
        if let foot {
            foot.ground.show(edges[.bottom]?.ground(over: foot.bar.placedFrame, at: .bottom))
            invalidateArrange()
        }
    }

    /// Shows `actions` on the bar at the page's foot; none takes the bar away.
    func showToolbar(_ actions: ChromeActions) {
        let made = actions.holdsNothing ? nil : toolbar ?? WinUIBottomToolbarView()
        made?.show(actions)
        guard made !== toolbar else { return }
        toolbar?.detach()
        foot = made.map { ($0, WinUIInsetGround()) }
        show(page?.barEdges ?? [:])
        holdChildren()
        invalidateMeasurements()
    }

    override func heldViews() -> [WinUIView] {
        super.heldViews() + (foot.map { [$0.ground.acrylic, $0.bar, $0.ground.line] } ?? []) + [topLine]
    }

    override func detach() {
        super.detach()
        toolbar?.detach()
    }

    /// How tall the bar at the foot stands at `width`; nought for none.
    private func footHeight(width: Double?) -> Double {
        if let width, !Self.inArrangement { toolbar?.fit(width: width) }
        return toolbar?.measured(width: width).height ?? 0
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        let bars = footHeight(width: width) + (heading?.height(width: width) ?? 0)
        return RowEdge.size(page: super.contentSize(width: width, height: RowEdge.pageHeight(in: height, row: bars)),
            row: bars)
    }

    /// Stands the content between its title and the bar at its foot, its room saying what a chain at the content stands
    /// its bands by and its scroller keeps clear.
    /// Design: docs/design/host/layout.md#a-rooms-chain
    override func arrange(in bounds: Rect) {
        var room = heading?.place(in: bounds) ?? bounds
        topLine.layout(Rect(x: room.x, y: room.y, width: room.width, height: 1))
        // Measured at the width the measure offered, which WinUI answers inside an arrangement from what it kept.
        let height = footHeight(width: room.width)
        if let foot, height > 0 {
            let place = FootBarPlace(height: height, safe: room, whole: room)
            foot.bar.layout(place.bar)
            if let edge = page?.barEdges[.bottom], foot.ground.shown?.frame != place.bar {
                foot.ground.show(edge.ground(over: place.bar, at: .bottom))
            }
            foot.ground.place()
            room = place.above
        }
        page?.standsContent(in: LayoutSpace(whole: room, safe: room, ground: room))
        super.arrange(in: room)
        page?.keepsScrollerClear(measure: WinUIZStackView.measure)
    }
}
