// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A page as UIKit's controllers hold it: its view standing within the safe area the bars leave - out to the screen's
/// edge where its content lets itself under them (`SafeAreaArithmetic`) - its background behind the bars too, its bar
/// item what the page says of its bar.
/// Design: docs/design/platforms/uikit/pages.md
@MainActor
final class UIKitPageController: UIViewController, UIKitSheetStanding {
    /// What runs once the controller has left the screen, as a sheet (`UIKitSheetStanding`).
    var leftScreen: (() -> Void)?

    /// The page's element, which stands its view.
    private weak var page: UIKitElement?

    /// The blur or glass a sidebar page stands on, under what it shows; nil while it stands on a color.
    private var ground: (view: UIKitBackdropView, material: HostMaterial)?

    /// The page's bottom view, over its foot.
    private let bottomView = UIKitBottomView()

    init(page: UIKitElement) {
        self.page = page
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("UIKitPageController is made in code")
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        leftScreen?()
    }

    override func loadView() {
        view = UIView()
        showBackground()
        if let shown = page?.view { view.addSubview(shown) }
        // The page lays itself out again as the keyboard moves, within its animation.
        // Design: docs/design/platforms/uikit/pages.md#the-keyboard
        UIKitKeyboardPlace.follow(view)
    }

    /// The edge the page's scroller shows under the bar at its top, as the bar's path declares it.
    private(set) var topEdge = ScrollEdgeTreatment.automatic

    /// Has the page's scroller show `edge` under the bar at its top, from its next layout.
    /// Design: docs/design/host/layout.md#a-bar-at-the-top
    func showTopEdge(_ edge: ScrollEdgeTreatment) {
        guard edge != topEdge else { return }
        topEdge = edge
        view.setNeedsLayout()
    }

    /// Shows `bar` - the page's bottom view - over its foot; nil for none.
    func showBottomView(_ bar: MountedElement?) {
        loadViewIfNeeded()
        bottomView.show(bar)
        if bar == nil {
            bottomView.removeFromSuperview()
        } else if bottomView.superview !== view {
            view.insertSubview(bottomView, aboveSubview: page?.view ?? view)
        }
        view.setNeedsLayout()
    }

    /// The page's background - its own, else its arrangement's (`pageBackground`), a color or a gradient - behind the
    /// whole screen it stands on, the bars and the notch included; where the page says none, a sidebar's ground, else
    /// the window's - what the window is made of under a page that paints nothing of its own - else the system's.
    /// Design: docs/design/platforms/uikit/pages.md#a-pages-background
    func showBackground() {
        let element = page?.element
        let painted = UIKitBrush(HostMaterial(element?.pageBackground).painted)
        showWash(painted)
        let color = painted.brush.isGradient ? nil : painted.brush.firstColor
        let sidebar = painted.isEmpty ? sidebarMaterial(of: element) : nil
        showGround(sidebar.flatMap { $0.material.blur == nil ? nil : $0.material })
        view.backgroundColor = color.flatMap(UIColor.init(stateUI:))
            ?? (ground == nil ? sidebar.flatMap(Self.ground(of:)) : .clear)
            ?? view.window?.backgroundColor ?? .systemBackground
    }

    /// The gradient the page stands on across its whole view, under what it shows, and the brush it paints; nil
    /// where the page stands on a color, or on what stands under a page that says none.
    private var wash: (layer: CALayer, brush: UIKitBrush)?

    /// Lays `brush` across the page's whole view, as large as it now stands, where it is a gradient; takes the
    /// gradient away for any other.
    private func showWash(_ brush: UIKitBrush) {
        guard brush.brush.isGradient else {
            wash?.layer.removeFromSuperlayer()
            wash = nil
            return
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        guard let laid = brush.layer(over: view.bounds, reusing: wash?.layer) else { return }
        if laid !== wash?.layer {
            wash?.layer.removeFromSuperlayer()
            view.layer.insertSublayer(laid, at: 0)
        }
        wash = (laid, brush)
    }

    /// The sidebar view's material for the place its sidebar page stands in, and whether that is over the detail; nil
    /// for a page that is no sidebar.
    /// Design: docs/design/host/pages.md#a-sidebars-material
    private func sidebarMaterial(of element: MountedElement?) -> (material: HostMaterial, over: Bool)? {
        guard let element, let split = element.placingParent, split.type == .sidebarView,
              split.arrangedChildren.first === element,
              let controller = splitViewController as? UIKitSidebarViewController
        else { return nil }
        return (split.sidebarMaterial(over: controller.overlays), controller.overlays)
    }

    /// The color a sidebar page stands on: its material's - over the detail, the window's ground where the sidebar view
    /// says none (`sidebarMaterial(over:)`) - else over the detail the system's background; nil beside the detail
    /// where the sidebar view says nothing.
    private static func ground(of sidebar: (material: HostMaterial, over: Bool)) -> UIColor? {
        sidebar.material.painted.flatMap { HostBrush($0).firstColor }.flatMap(UIColor.init(stateUI:))
            ?? (sidebar.over ? .systemBackground : nil)
    }

    /// Lays `material`'s blur or glass under what the page shows - a blur's tint washed over it, glass tinted in
    /// itself - or takes it away for nil.
    /// Design: docs/design/platforms/uikit/pages.md#a-sidebar-view
    private func showGround(_ material: HostMaterial?) {
        guard let material else {
            ground?.view.removeFromSuperview()
            ground = nil
            return
        }
        let shown = ground?.view ?? UIKitBackdropView()
        if ground == nil { view.insertSubview(shown, at: 0) }
        ground = (shown, material)
        layGround()
    }

    /// The ground across the page's whole view, as large as it now stands.
    private func layGround() {
        guard let (shown, material) = ground else { return }
        shown.frame = view.bounds
        shown.show(material, as: .rounded([0, 0, 0, 0]))
        let wash = shown.showsGlass ? UIKitBrush() : UIKitBrush(material.paint)
        shown.lay(wash, stroke: UIKitBrush(), width: 0, over: view.bounds, along: .rectangle)
    }

    override func viewIsAppearing(_ animated: Bool) {
        super.viewIsAppearing(animated)
        showBackground()
    }

    /// The safe area the page's content stands in: clear of the screen's bars, the notch, the keyboard, and the
    /// window's own controls in its corner - an iPad's window - which a bar over the page stands clear of already.
    var safeInsets: UIEdgeInsets {
        var insets = view.edgeInsets(for: .safeArea(cornerAdaptation: .vertical))
        insets.bottom = SafeAreaArithmetic.bottom(system: insets.bottom, keyboard: UIKitKeyboardPlace.height(over: view))
        return insets
    }

    /// How far the page's room stands from its leading edge while a sidebar slides beside it - as far as the sidebar
    /// has come - in place of the safe area UIKit gives at once for where the sidebar is going; nil for none.
    /// Design: docs/design/platforms/uikit/pages.md#a-sidebar-view
    private(set) var slidingInset: CGFloat? {
        didSet { if slidingInset != oldValue { view.setNeedsLayout() } }
    }

    /// Where the sidebar sliding beside the page goes - shown or folded away - while it slides.
    private var slidesTo: Bool?

    /// Stands the page's room `inset` from its leading edge as a sidebar slides beside it toward `showing`; nil stands
    /// it by its safe area.
    func slide(inset: CGFloat?, showing: Bool?) {
        slidesTo = inset == nil ? nil : showing
        slidingInset = inset
    }

    /// The room the page rests in once the sidebar sliding beside it rests, the width it stood at as the slide set
    /// out, and where the sidebar went as they were read.
    private var resting: (room: Size, from: Double, showing: Bool?)?

    /// As a slide sets out, binds the page's texts while every box follows the slide live: their boxes grow from the
    /// ones they stand in to the ones they will rest in - the page laid out once there to read them - their words
    /// laid out there from the start; each frame, says how far the room has come; told nil, lets them go.
    /// Design: docs/design/host/motion.md#a-sidebar-sliding
    private func bindWords(resting room: Size?, standing width: Double) {
        guard let page, let layouts = page.host?.runtime.travelingLayouts else { return }
        guard let room else {
            if resting != nil { layouts.letWordsGo() }
            resting = nil
            return
        }
        // Read once as the slide sets out, when UIKit gives the safe area of where the sidebar goes; again only as it
        // turns back.
        if let resting, resting.showing == slidesTo {
            let span = resting.room.width - resting.from
            layouts.roomProgress = abs(span) < 0.5 ? 1 : (width - resting.from) / span
            return
        }
        resting = (room, width, slidesTo)
        layouts.bindWords(under: page.element) {
            page.travels(to: Rect(x: 0, y: 0, width: room.width, height: room.height))
            page.view?.layoutIfNeeded()
            page.travels(to: nil)
        }
    }

    /// Whether the page's leading edge is its right one.
    private var leadsRight: Bool { view.effectiveUserInterfaceLayoutDirection == .rightToLeft }

    /// How far the page's safe area stands from its leading edge.
    var leadingSafeInset: Double { leadsRight ? safeInsets.right : safeInsets.left }

    /// The page's safe insets, the leading one where a sidebar sliding beside it stands.
    private var insets: UIEdgeInsets {
        var insets = safeInsets
        if let inset = slidingInset {
            if leadsRight { insets.right = inset } else { insets.left = inset }
        }
        return insets
    }

    /// Whether a sidebar view's sidebar stands beside this page - in its detail - rather than over it, or slides so.
    private var standsBesideASidebar: Bool {
        guard let split = splitViewController, let detail = split.viewController(for: .secondary),
              slidingInset != nil || [.oneBesideSecondary, .twoBesideSecondary].contains(split.displayMode)
        else { return false }
        var controller: UIViewController? = self
        while let shown = controller, shown !== detail { controller = shown.parent }
        return controller != nil
    }

    /// The whole room the page stands in: its view, but for a sidebar beside it - UIKit lays the detail under that
    /// column, which is no part of what the page runs under.
    private var whole: CGRect {
        guard standsBesideASidebar else { return view.bounds }
        var beside = UIEdgeInsets.zero
        if leadsRight { beside.right = insets.right } else { beside.left = insets.left }
        return view.bounds.inset(by: beside)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layGround()
        if let wash { showWash(wash.brush) }
        // The bars over the page are its safe area's as the screen's are: content stands clear of them, or under.
        // Design: docs/design/host/layout.md#the-safe-area
        let (inside, whole) = (view.bounds.inset(by: insets), whole)
        let wholeRect = Rect(x: whole.minX, y: whole.minY, width: whole.width, height: whole.height)
        let bar = bottomView.superview === view
            ? bottomView.place(safe: Rect(x: inside.minX, y: inside.minY, width: inside.width, height: inside.height),
                              whole: wholeRect)
            : nil
        let safe = bar?.safe ?? Rect(x: inside.minX, y: inside.minY, width: inside.width, height: inside.height)
        // The page's space, a chain at its content standing its bands by it. Design: docs/design/host/layout.md#a-rooms-chain
        page?.element.standsContent(in: LayoutSpace(whole: wholeRect, safe: safe, ground: wholeRect))
        let room = SafeAreaArithmetic.room(
            safe: safe, whole: wholeRect,
            edges: page?.element.contentIgnoresSafeArea ?? [], direction: page?.element.layoutDirection ?? .leftToRight)
        // While a sidebar slides beside it, every box of the page follows the slide live and each text's words stand
        // laid out where they rest - UIKit gives the safe area of where the sidebar is going at once.
        bindWords(
            resting: slidingInset.map { Size(width: room.width + Double($0) - leadingSafeInset, height: room.height) },
            standing: room.width)
        page?.placedFrame = room
        let scroller = page?.element.pageScroller?.uiKit.view as? UIKitPageScroller
        let standing = { [self] in
            if let scroller {
                if let page { page.element.keepClear(
                    on: scroller, standardSpacing: UIKitZStackView.standardSpacing, measure: UIKitZStackView.measure) }
                else { scroller.keepClear(.none) }
            }
            bottomView.stand(at: bar, edge: page?.element.chromeBottomViewEdge ?? .automatic, scroller: scroller?.scroller)
        }
        if bottomView.arrives(at: bar) {
            // A bar arriving, and what it changes in the page, stand at once: inside an animation - UIKit's slide of
            // a sidebar, the page laid out for the first time - each travels from the column's top.
            UIView.performWithoutAnimation {
                standing()
                UIKitBottomView.layOutWhole(bottomView)
                if let scroller { UIKitBottomView.layOutWhole(scroller.scroller) }
            }
        } else {
            standing()
        }
        scroller?.scroller.topEdgeEffect.show(topEdge)
        page?.view?.layoutIfNeeded()
        // What reads a frame says where it stands within this pass, and what that moves is laid out again: a room
        // UIKit alone narrowed - a sidebar sliding - places its layout in the frame that measured it.
        // Design: docs/design/host/runtime.md#where-a-view-stands
        if page?.host?.runtime.frames.reportLaidOut() == true { page?.view?.layoutIfNeeded() }
    }
}

extension UIViewController {
    /// Has every page under this controller - its children, and what it presents - show its background again.
    func showPageBackgrounds() {
        (self as? UIKitPageController)?.showBackground()
        for child in children { child.showPageBackgrounds() }
        presentedViewController?.showPageBackgrounds()
    }
}
#endif
