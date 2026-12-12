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
final class AppKitPaneView: AppKitSingleChildView, AppKitRoom {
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

    /// The column's visible page's bottom view, over the pane's foot.
    private let bottomView = AppKitBottomView()

    /// The band under the toolbar showing its edge while the column's rows pass under it.
    private let topEdge = AppKitTopEdgeView()

    /// Whether macOS draws its own automatic edge under the toolbar over this pane - a sidebar's.
    var macOSDrawsItsEdge: Bool {
        get { topEdge.macOSDrawsItsEdge }
        set { topEdge.macOSDrawsItsEdge = newValue }
    }

    /// Shows the column's visible page's bottom view and its bar at its foot, or takes them away where it declares
    /// neither.
    func showBottomView() {
        bottomView.show(column?.visiblePage)
        if !bottomView.showsAnything {
            bottomView.removeFromSuperview()
        } else if bottomView.superview !== self {
            addSubview(bottomView, positioned: .above, relativeTo: nil)
        }
        needsLayout = true
    }

    override func setItem(_ item: AppKitLayoutChild?) {
        super.setItem(item)
        if bottomView.showsAnything, bottomView.superview !== self { addSubview(bottomView, positioned: .above, relativeTo: nil) }
    }

    /// Where the bottom view stands at the pane's foot; nil where it shows none.
    private var bottomViewPlace: BottomViewPlace? {
        bottomView.superview === self ? bottomView.place(safe: safeAreaRect.placed, whole: bounds.placed) : nil
    }

    /// The pane's width once its sidebar rests, while the window's sidebar button folds it away or opens it; nil while
    /// it stands. Design: docs/design/host/motion.md#a-sidebar-sliding
    var restingWidth: Double? {
        didSet { if restingWidth != oldValue { needsLayout = true } }
    }

    /// The room the column's content stands in against the pane's safe area, its bottom view standing over its foot:
    /// while its sidebar folds or opens, the room it will rest in, from its leading edge, the pane traveling around it.
    override var childRoom: Rect {
        let page = column?.visiblePage
        let room = SafeAreaArithmetic.room(
            safe: bottomViewPlace?.safe ?? safeAreaRect.placed, whole: bounds.placed,
            edges: page?.contentIgnoresSafeArea ?? [], direction: page?.layoutDirection ?? .leftToRight)
        guard let restingWidth else { return room }
        let more = restingWidth - Double(bounds.width)
        let leadsRight = (page?.layoutDirection ?? .leftToRight) == .rightToLeft
        return Rect(x: leadsRight ? room.x - more : room.x, y: room.y, width: room.width + more, height: room.height)
    }

    override func layout() {
        super.layout()
        let place = bottomViewPlace
        let scroller = column?.visiblePage?.pageScroller?.appKit.view as? AppKitPageScroller
        scroller?.keepClear(SafeAreaArithmetic.clearance(room: childRoom, safe: place?.safe ?? safeAreaRect.placed))
        bottomView.stand(at: place, over: column?.visiblePage, scroller: scroller)
        if topEdge.superview !== self { addSubview(topEdge, positioned: .above, relativeTo: item?.view) }
        topEdge.stand(
            in: Rect(x: 0, y: 0, width: bounds.width, height: max(0, safeAreaRect.minY)), over: column?.visiblePage,
            scroller: scroller)
        scroller?.standingChanged = { [weak self] in
            self?.bottomView.follow()
            self?.topEdge.follow()
        }
        if barBrush.paints { needsDisplay = true }
        layOutReporting(item?.view)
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
