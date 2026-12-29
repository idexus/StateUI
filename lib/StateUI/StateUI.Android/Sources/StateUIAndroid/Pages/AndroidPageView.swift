// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page: its content in the room the safe area gives it - clear of what stands over the page, or under it where
/// the content says so - its scroller keeping clear what it reaches under (`SafeAreaArithmetic`); its bar at its foot
/// beside the content, as Android's bars stand (`FootBarPlace`), and the line along each bar while rows go on past it.
/// Design: docs/design/platforms/android/pages.md#the-safe-area
@MainActor
final class AndroidPageView: AndroidSingleChildView {
    private weak var page: MountedElement?

    /// The lines along the bars' edges at the page's top and foot while rows go on past them, whatever the edge shows:
    /// Android draws none for a bar beside its page.
    private let (topLine, line) = (AndroidSeparatorView(), AndroidSeparatorView())
    private let navigationGround = AndroidGroundView()

    /// The page's bar at its foot, Android's toolbar holding its actions; nil while it holds none.
    private(set) var toolbar: AndroidBarView?

    /// The top toolbar of a page that stands alone (`MountedElement.showsItsOwnBar`).
    private(set) var actionBar: AndroidBarView?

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
        navigationGround.setIgnoresInput(true)
        show(page.barEdges)
    }

    /// Shows `actions` on the bar at the page's foot; nil for none. The bar, where one shows.
    func showFootBar(_ actions: AndroidBarView.Content?) -> AndroidBarView? {
        let made = actions.map { _ in toolbar ?? AndroidBarView() }
        defer { requestLayout() }
        if let made, let actions { made.show(actions) }
        guard made !== toolbar else { return made }
        if made == nil { toolbar?.detach() }
        toolbar = made
        holdChildren()
        return made
    }

    /// Shows the line along each bar whose edge holds one, `edges` the bars' as they stand (`barEdges`).
    /// Design: docs/design/host/layout.md#a-scrolling-boundary
    func show(_ edges: [RoomSide: BarEdge]) {
        topLine.setDrawn(edges[.top]?.holdsLine == true)
        line.setDrawn(edges[.bottom]?.holdsLine == true)
        // A touching inset owns the divider. Continue its color under the transparent system bar.
        let edge = edges[.bottom]
        navigationGround.setDrawn(edge?.holdsLine == false)
        if let edge, !edge.holdsLine { navigationGround.paint(edge.hue) }
    }

    override func detach() {
        super.detach()
        toolbar?.detach()
        actionBar?.detach()
    }

    override func heldViews() -> [AndroidView] {
        (actionBar.map { [$0] } ?? []) + super.heldViews() + (toolbar.map { [$0, line] } ?? [navigationGround]) + [topLine]
    }

    override func arrange(in bounds: Rect) {
        let (barInsets, pageInsets) = actionBar == nil ? (.none, roomInsets) : roomInsets.underABarAtTheTop
        actionBar?.pad(barInsets)
        let top = actionBar?.height(width: bounds.width) ?? 0
        actionBar?.layout(Rect(x: bounds.x, y: bounds.y, width: bounds.width, height: top))
        let pageBounds = Rect(x: bounds.x, y: bounds.y + top, width: bounds.width, height: max(0, bounds.height - top))
        let safe = Rect(
            x: pageBounds.x + pageInsets.left, y: pageBounds.y + pageInsets.top,
            width: max(0, pageBounds.width - pageInsets.left - pageInsets.right),
            height: max(0, pageBounds.height - pageInsets.top - pageInsets.bottom))
        // Its ground runs the page's whole width, as the bar at the top's does, its actions clear of the sides.
        toolbar?.pad(Clearance(top: 0, left: pageInsets.left, bottom: 0, right: pageInsets.right))
        let place = toolbar.map { FootBarPlace(height: $0.height(width: bounds.width), safe: safe, whole: pageBounds) }
        // The bar stands beside the content, as the bar at the top does: the content's room ends above it.
        let (whole, clear) = place.map { ($0.above, $0.safe) } ?? (pageBounds, safe)
        // The page's space, a chain at its content standing its bands by it. Design: docs/design/host/layout.md#a-rooms-chain
        page?.standsContent(in: LayoutSpace(whole: whole, safe: clear, ground: whole))
        let room = page?.contentRoom ?? clear
        if let item = items.first, item.isShown {
            item.view.layout(SingleChildArithmetic.place(of: item, in: room, direction: direction))
        }
        if let place {
            toolbar?.layout(Rect(x: bounds.x, y: place.bar.y, width: bounds.width, height: place.bar.height))
            line.layout(Rect(x: bounds.x, y: place.bar.y, width: bounds.width, height: 1))
        } else {
            navigationGround.layout(Rect(x: bounds.x, y: safe.y + safe.height, width: bounds.width, height: pageInsets.bottom))
        }
        topLine.layout(Rect(x: bounds.x, y: safe.y, width: bounds.width, height: 1))
        page?.keepsScrollerClear(measure: AndroidZStackView.measure)
    }
}
