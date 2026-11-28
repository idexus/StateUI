// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page: its content under its title where the window heads it; its bottom view beneath the content above its bar at
/// its foot, beside the content as Windows' bars stand (`BottomViewPlace`); and the line along each bar's edge while
/// rows go on past it.
/// Design: docs/design/platforms/winui/pages.md#a-pages-view
@MainActor
final class WinUIPageView: WinUISingleChildView {
    /// The page's bottom view beneath its content; nil for none.
    private var bottomView: WinUILayoutChild?

    /// The line along the bar's top while rows go on past it - its hard edge, which WinUI draws for none.
    private let line = WinUISeparatorView.separator()

    /// The edge the bar shows while rows go on past it.
    private(set) var edge = ScrollEdgeTreatment.automatic

    /// The page's scroller, whose rows going on the lines follow.
    private weak var scroller: WinUIPageScroller?

    /// The line along the page's top, under the bar standing over it, while rows go on past the bar's foot - its edge
    /// (`barScrollEdge`), the hard one where the edge is the platform's.
    private let topLine = WinUISeparatorView.separator()

    /// The edge the bar over the page shows while rows go on past its foot.
    private(set) var topEdge = ScrollEdgeTreatment.automatic

    /// The page's bar at its foot, beneath its bottom view; nil while it holds no action.
    private(set) var toolbar: WinUIBottomToolbarView?

    override init() {
        super.init()
        showLines()
    }

    /// Shows `bar` - the page's bottom view - beneath its content, with `edge` while `scroller`'s rows go on past it;
    /// nil for none.
    /// Design: docs/design/host/layout.md#a-bar-at-the-foot
    func showBottomView(_ bar: WinUILayoutChild?, edge: ScrollEdgeTreatment, scroller: WinUIPageScroller?) {
        let held = bar?.view !== bottomView?.view
        (bottomView, self.edge) = (bar, edge)
        follow(scroller)
        guard held else { return }
        holdChildren()
        invalidateMeasurements()
    }

    /// Shows `edge` under the bar over the page while `scroller`'s rows go on past its foot.
    /// Design: docs/design/host/layout.md#a-bar-at-the-top
    func showTopEdge(_ edge: ScrollEdgeTreatment, scroller: WinUIPageScroller?) {
        topEdge = edge
        follow(scroller)
    }

    /// Shows `actions` on the bar at the page's foot, beneath its bottom view; none takes the bar away.
    func showToolbar(_ actions: ChromeActions) {
        let made = actions.isEmpty ? nil : toolbar ?? WinUIBottomToolbarView()
        made?.show(actions)
        guard made !== toolbar else { return }
        toolbar?.detach()
        toolbar = made
        holdChildren()
        invalidateMeasurements()
    }

    /// Follows `scroller`'s rows with the lines.
    private func follow(_ scroller: WinUIPageScroller?) {
        self.scroller = scroller
        scroller?.standingChanged = { [weak self] in self?.showLines() }
        showLines()
    }

    /// Shows each line while its bar shows an edge and rows go on past it.
    private func showLines() {
        line.setShown(
            (bottomView != nil || toolbar != nil) && edge != .none
                && ToolbarEdge.bottom.continues(scroller: scroller?.standing))
        topLine.setShown(topEdge != .none && ToolbarEdge.top.continues(scroller: scroller?.standing))
    }

    override func heldViews() -> [WinUIView] {
        super.heldViews() + (bottomView.map { [$0.view] } ?? []) + (toolbar.map { [$0] } ?? [])
            + (bottomView != nil || toolbar != nil ? [line] : []) + [topLine]
    }

    override func detach() {
        super.detach()
        toolbar?.detach()
    }

    /// How tall the bottom view and the bar at the foot stand at `width`; nought for neither.
    private func footHeight(width: Double?) -> Double {
        (shownBottomView.map { SingleChildArithmetic.size(of: $0, width: width).height } ?? 0)
            + (toolbar?.measured(width: width).height ?? 0)
    }

    override func contentSize(width: Double?) -> Size {
        var size = super.contentSize(width: width)
        let foot = footHeight(width: width)
        if foot > 0 { size = RowEdge.size(page: size, row: foot) }
        guard let heading else { return size }
        return RowEdge.size(page: size, row: heading.height(width: width))
    }

    override func arrange(in bounds: Rect) {
        var room = heading?.place(in: bounds) ?? bounds
        topLine.layout(Rect(x: room.x, y: room.y, width: room.width, height: 1))
        // Measured at the width the measure offered, which WinUI answers inside an arrangement from what it kept.
        let foot = footHeight(width: room.width)
        if foot > 0 {
            let place = BottomViewPlace(height: foot, safe: room, whole: room)
            let bottomViewHeight = shownBottomView.map {
                SingleChildArithmetic.size(of: $0, width: room.width).height
            } ?? 0
            if let shown = shownBottomView {
                let shownRoom = Rect(x: place.bar.x, y: place.bar.y, width: place.bar.width, height: bottomViewHeight)
                shown.view.layout(SingleChildArithmetic.place(of: shown, in: shownRoom, direction: direction))
            }
            toolbar?.layout(
                Rect(x: room.x, y: place.bar.y + bottomViewHeight, width: room.width, height: foot - bottomViewHeight))
            line.layout(Rect(x: room.x, y: place.bar.y, width: room.width, height: 1))
            room = place.above
        }
        super.arrange(in: room)
    }

    /// The bottom view while it shows.
    private var shownBottomView: WinUILayoutChild? {
        bottomView.flatMap { $0.isShown ? $0 : nil }
    }
}
