// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(macOS)
import AppKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One pane of a sidebar view, a room: its column's content stands against the safe area as a window's page does,
/// the bars' brush paints the part they cover, and a sidebar's pane stands on its sidebar view's material.
/// Design: docs/design/platforms/appkit/views.md#a-sidebars-material
@MainActor
final class AppKitPaneView: AppKitSingleChildView, AppKitRoom, AppKitBarredRoom {
    /// What the window's bars are painted with - a color or a gradient - over `barBand`.
    var barBrush = AppKitBrush() {
        didSet { if barBrush != oldValue { needsDisplay = true } }
    }

    /// What the pane stands on - a color, a gradient, a blur or glass - drawn as a layout draws its box.
    let ground = AppKitBox()

    /// Stands the pane on `background`, the sidebar view's material; nil leaves the system's own.
    func showGround(_ background: MemberValue?) {
        ground.apply(background: background, stroke: nil, lineWidth: nil, shape: nil, clips: false, to: self)
    }

    /// The part of this pane the window's title bar and toolbar cover.
    var barBand: NSRect {
        NSRect(x: 0, y: 0, width: bounds.width, height: max(0, safeAreaRect.minY))
    }

    /// The column the pane holds, whose visible page says which edges its content runs under.
    weak var column: MountedElement? {
        didSet { needsLayout = true }
    }

    /// The insets of the arrangements the column shows; its sidebar view's own stand in the window.
    let insets = AppKitArrangementInsets()

    /// The space the column's page stands in, past the insets around it; the pane's own before its first layout.
    private var space: LayoutSpace?

    /// The column's visible page's bar at its foot, over the pane's.
    private let footBar = AppKitFootBar()

    /// The band under the toolbar showing its edge while the column's rows pass under it.
    private let topEdge = AppKitBarEdgeView(at: .top)

    /// Whether macOS draws its own automatic edge under the toolbar over this pane - a sidebar's.
    var macOSDrawsItsEdge: Bool {
        get { topEdge.macOSDrawsItsEdge }
        set { topEdge.macOSDrawsItsEdge = newValue }
    }

    /// Shows the column's visible page's bar at its foot, or takes it away where it declares none.
    func showFootBar(beside pane: AppKitPaneView) {
        footBar.neighbor = pane.footBar
        footBar.show(column?.visiblePage)
        if !footBar.showsAnything {
            footBar.removeFromSuperview()
        } else if footBar.superview !== self {
            addSubview(footBar, positioned: .above, relativeTo: nil)
        }
        needsLayout = true
    }

    @discardableResult
    override func setItem(_ item: AppKitLayoutChild?) -> Bool {
        let changed = super.setItem(item)
        if footBar.showsAnything, footBar.superview !== self { addSubview(footBar, positioned: .above, relativeTo: nil) }
        return changed
    }

    /// Where the bar at the pane's foot stands; nil where it shows none.
    private var footBarPlace: FootBarPlace? {
        footBar.superview === self
            ? footBar.place(safe: space?.safe ?? safeAreaRect.placed, whole: space?.whole ?? bounds.placed) : nil
    }

    /// The room the column's content stands in against the pane's safe area, the bar at its foot standing over it.
    override var childRoom: Rect {
        let page = column?.visiblePage
        return SafeAreaArithmetic.room(
            safe: footBarPlace?.safe ?? space?.safe ?? safeAreaRect.placed, whole: space?.whole ?? bounds.placed,
            edges: page?.contentIgnoresSafeArea ?? [], direction: page?.layoutDirection ?? .leftToRight)
    }

    /// What the pane does as it is laid out at its width, before its column: a sidebar folding beside it says how
    /// far it has come.
    var laysOut: ((Double) -> Void)?

    override func layout() {
        laysOut?(Double(bounds.width))
        let pane = LayoutSpace(whole: bounds.placed, safe: safeAreaRect.placed, ground: bounds.placed)
        let places = column?.visiblePage?.placesAroundPage(
            past: column?.enclosing(type: .sidebarView), in: pane, measure: AppKitZStackView.measure)
        let space = insets.stand(places, in: self, over: item?.view, of: pane)
        self.space = space
        let place = footBarPlace
        let safe = place?.safe ?? space.safe
        // The page's space, a chain at its content standing its bands by it. Design: docs/design/host/layout.md#a-rooms-chain
        column?.visiblePage?.standsContent(in: LayoutSpace(whole: space.whole, safe: safe, ground: space.ground))
        super.layout()
        column?.visiblePage?.keepsScrollerClear(measure: AppKitZStackView.measure)
        footBar.stand(at: place)
        if topEdge.superview !== self { addSubview(topEdge, positioned: .above, relativeTo: item?.view) }
        topEdge.frame = barBand
        topEdge.showEdge(of: column?.visiblePage)
        if barBrush.paints { needsDisplay = true }
        layOutReporting(item?.view)
    }

    func showBarEdges(of page: MountedElement) {
        guard page === column?.visiblePage else { return }
        topEdge.showEdge(of: page)
        footBar.showEdge()
    }

    /// The whole of the view under a transform, which AppKit leaves out of what it takes for visible.
    override var visibleRect: NSRect { drawnRect(visible: super.visibleRect) }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        ground.draw(in: bounds)
        guard barBrush.paints else { return }
        // Design: docs/design/platforms/appkit/runtime.md#the-bars-band
        let window = self.window?.contentView.map { convert($0.bounds, from: $0) } ?? bounds
        let across = NSRect(x: window.minX, y: barBand.minY, width: window.width, height: barBand.height)
        barBrush.draw(in: NSBezierPath(rect: barBand), bounds: across)
    }
}

#endif
