// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page: its content in the room the safe area gives it - clear of what stands over the page, or under it where
/// the content says so - its scroller keeping clear what it reaches under (`SafeAreaArithmetic`); its bottom view at
/// its foot above its bar at its foot, beside the content as Android's bars stand (`BottomViewPlace`).
/// Design: docs/design/platforms/android/pages.md#the-safe-area
@MainActor
final class AndroidPageView: AndroidSingleChildView {
    private weak var page: MountedElement?

    /// The page's bottom view, whose values the page reads again each time it lays out: it stands in a slot, which no
    /// layout arranges.
    private weak var bar: MountedElement?

    /// The bottom view, held after the content's.
    private var barView: AndroidView?

    /// The line along the bar's top while rows go on past it - its hard edge, which Android draws for none.
    private let line = AndroidSeparatorView()

    /// The edge the bar shows while rows go on past it.
    private(set) var edge = ScrollEdgeTreatment.automatic

    /// The line along the page's top, under the bar standing beside it, while rows go on past the bar's foot - its
    /// edge (`barScrollEdge`), the hard one where the edge is the platform's.
    private let topLine = AndroidSeparatorView()

    /// The edge the bar over the page shows while rows go on past its foot.
    private(set) var topEdge = ScrollEdgeTreatment.automatic

    /// The page's bar at its foot, Android's toolbar holding its actions; nil while it holds none.
    private(set) var toolbar: AndroidBarView?

    /// The top toolbar of a window showing this page directly.
    private var actionBar: AndroidBarView?

    func actionBar(taking words: AndroidBarView.Words?) -> AndroidBarView? {
        guard actionBar?.words != words else { return actionBar }
        actionBar?.detach()
        actionBar = words.map { AndroidBarView(words: $0) }
        holdChildren()
        invalidateMeasurements()
        return actionBar
    }

    init(page: MountedElement) {
        self.page = page
        super.init()
    }

    /// Shows `bar` - the page's bottom view - at its foot, with `edge` while rows go on past it, above the bar at its
    /// foot showing `actions`; nil for none. The bar at the foot, where one shows.
    func showBottomView(_ bar: MountedElement?, edge: ScrollEdgeTreatment,
        toolbar actions: AndroidBarView.Content?) -> AndroidBarView? {
        self.bar = bar
        self.edge = edge
        let view = bar?.android.layoutItem?.view
        let made = actions.map { _ in toolbar ?? AndroidBarView() }
        defer { requestLayout() }
        if let made, let actions { made.show(actions) }
        guard view !== barView || made !== toolbar else { return made }
        if made == nil { toolbar?.detach() }
        (barView, toolbar) = (view, made)
        holdChildren()
        return made
    }

    /// Shows `edge` under the bar over the page while rows go on past its foot.
    /// Design: docs/design/host/layout.md#a-bar-at-the-top
    func showTopEdge(_ edge: ScrollEdgeTreatment) {
        guard edge != topEdge else { return }
        topEdge = edge
        requestLayout()
    }

    override func detach() {
        super.detach()
        toolbar?.detach()
        actionBar?.detach()
    }

    override func heldViews() -> [AndroidView] {
        (actionBar.map { [$0] } ?? []) + super.heldViews() + (barView.map { [$0] } ?? []) + (toolbar.map { [$0] } ?? [])
            + (barView != nil || toolbar != nil ? [line] : []) + [topLine]
    }

    override func arrange(in bounds: Rect) {
        guard let item = items.first, item.isShown else { return }

        let (barInsets, pageInsets) = actionBar == nil ? (.none, roomInsets) : roomInsets.underABarAtTheTop
        actionBar?.pad(barInsets)
        let top = actionBar?.height(width: bounds.width) ?? 0
        actionBar?.layout(Rect(x: bounds.x, y: bounds.y, width: bounds.width, height: top))
        let pageBounds = Rect(x: bounds.x, y: bounds.y + top, width: bounds.width, height: max(0, bounds.height - top))
        let safe = Rect(
            x: pageBounds.x + pageInsets.left, y: pageBounds.y + pageInsets.top,
            width: max(0, pageBounds.width - pageInsets.left - pageInsets.right),
            height: max(0, pageBounds.height - pageInsets.top - pageInsets.bottom))
        let barItem = bar?.android.layoutItem.flatMap { $0.isShown ? $0 : nil }
        let viewHeight = barItem.map { SingleChildArithmetic.size(of: $0, width: safe.width).height } ?? 0
        let toolbarHeight = toolbar?.height(width: bounds.width) ?? 0
        let place = barItem != nil || toolbar != nil
            ? BottomViewPlace(height: viewHeight + toolbarHeight, safe: safe, whole: pageBounds) : nil
        // The bar stands beside the content, as the bar at the top does: the content's room ends above it.
        let (whole, clear) = place.map { ($0.above, $0.safe) } ?? (pageBounds, safe)
        // The page's space, a chain at its content standing its bands by it. Design: docs/design/host/layout.md#a-rooms-chain
        page?.standsContent(in: LayoutSpace(whole: whole, safe: clear, ground: whole))
        let room = SafeAreaArithmetic.room(
            safe: clear, whole: whole, edges: page?.contentIgnoresSafeArea ?? [],
            direction: page?.layoutDirection ?? direction)
        item.view.layout(SingleChildArithmetic.place(of: item, in: room, direction: direction))
        if let place {
            let viewRoom = Rect(x: place.bar.x, y: place.bar.y, width: place.bar.width, height: viewHeight)
            if let barItem { barItem.view.layout(SingleChildArithmetic.place(of: barItem, in: viewRoom, direction: direction)) }
            toolbar?.layout(Rect(x: bounds.x, y: place.bar.y + viewHeight, width: bounds.width, height: toolbarHeight))
            line.layout(Rect(x: bounds.x, y: place.bar.y, width: bounds.width, height: 1))
        }
        topLine.layout(Rect(x: bounds.x, y: safe.y, width: bounds.width, height: 1))
        let scroller = page?.pageScroller?.android.view as? AndroidPageScroller
        if let scroller {
            if let page { page.keepClear(
                on: scroller, standardSpacing: AndroidZStackView.standardSpacing, measure: AndroidZStackView.measure) }
            else { scroller.keepClear(.none) }
        }
        let follow: () -> Void = { [weak self, weak scroller] in
            guard let self else { return }
            line.setShown(edge != .none && ToolbarEdge.bottom.continues(scroller: scroller?.standing))
            topLine.setShown(topEdge != .none && ToolbarEdge.top.continues(scroller: scroller?.standing))
        }
        scroller?.standingChanged = follow
        follow()
    }
}
