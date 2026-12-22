// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page: its content under its title where the window heads it; its bar at its foot beneath the content, beside it as
/// Windows' bars stand (`FootBarPlace`); and the line along each bar while rows go on past it.
/// Design: docs/design/platforms/winui/pages.md#a-pages-view
@MainActor
final class WinUIPageView: WinUISingleChildView {
    private weak var page: MountedElement?

    /// The lines along the bars' edges at the page's top and foot while rows go on past them, whatever the edge shows:
    /// WinUI draws none for a bar beside its page.
    private let (topLine, line) = (WinUISeparatorView.separator(), WinUISeparatorView.separator())

    /// The page's bar at its foot; nil while it holds no action.
    private(set) var toolbar: WinUIBottomToolbarView?

    /// The view of `page`; of none, a page's alone.
    init(page: MountedElement? = nil) {
        self.page = page
        super.init()
        show(page?.barEdges ?? [:])
    }

    /// Shows the line along each bar whose edge holds one, `edges` the bars' as they stand (`barEdges`).
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func show(_ edges: [RoomSide: BarEdge]) {
        topLine.setShown(edges[.top]?.holdsLine == true)
        line.setShown(edges[.bottom]?.holdsLine == true)
    }

    /// Shows `actions` on the bar at the page's foot; none takes the bar away.
    func showToolbar(_ actions: ChromeActions) {
        let made = actions.isEmpty ? nil : toolbar ?? WinUIBottomToolbarView()
        made?.show(actions)
        guard made !== toolbar else { return }
        toolbar?.detach()
        toolbar = made
        holdChildren()
        invalidateMeasurements()
    }

    override func heldViews() -> [WinUIView] {
        super.heldViews() + (toolbar.map { [$0, line] } ?? []) + [topLine]
    }

    override func detach() {
        super.detach()
        toolbar?.detach()
    }

    /// How tall the bar at the foot stands at `width`; nought for none.
    private func footHeight(width: Double?) -> Double {
        toolbar?.measured(width: width).height ?? 0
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
        let foot = footHeight(width: room.width)
        if let toolbar, foot > 0 {
            let place = FootBarPlace(height: foot, safe: room, whole: room)
            toolbar.layout(place.bar)
            line.layout(Rect(x: room.x, y: place.bar.y, width: room.width, height: 1))
            room = place.above
        }
        page?.standsContent(in: LayoutSpace(whole: room, safe: room, ground: room))
        super.arrange(in: room)
        if let page, let scroller = page.pageScroller?.winUI.view as? WinUIPageScroller {
            page.keepClear(on: scroller, measure: WinUIZStackView.measure)
        }
    }
}
