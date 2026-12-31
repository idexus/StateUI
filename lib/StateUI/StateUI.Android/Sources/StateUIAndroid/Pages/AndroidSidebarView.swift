// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIAndroid

/// A SidebarView: its detail - a page in a column under a bar of its own - and its sidebar - a drawer sliding over the
/// detail where the room is narrow, beside it where it is wide.
/// Design: docs/design/platforms/android/pages.md#a-sidebar-view
@MainActor
final class AndroidSidebarView: AndroidLayoutView {
    /// The width from which the sidebar stands beside the detail rather than over it, in points.
    static let sideBySide = 720.0

    /// How long the drawer slides over the detail, in milliseconds.
    static let slide: Int64 = 250

    /// Whether the sidebar shows.
    private(set) var isPresented = false

    /// Whether the sidebar slides over the detail, as the room was when the view was last laid out.
    private(set) var overlays = true

    /// What the split does when the user taps the detail beside an open drawer: closes it.
    var onScrimTapped: (() -> Void)?

    /// What the split does when its first room shows the sidebar, said as the user's.
    var onAdapted: (() -> Void)?

    /// What the split does when a new room stands the sidebar over the detail rather than beside it, or back.
    var onPlaced: (() -> Void)?

    /// The colors the sidebar stands on beside the detail and over it, as the sidebar view says them; nil for the
    /// platform's own.
    var grounds: (beside: Int32?, over: Int32?) = (nil, nil) {
        didSet { if grounds != oldValue { ground() } }
    }

    /// The split's one adaptation, by the host layer's rule.
    private var adaptation = SidebarAdaptation()

    /// The sidebar's column - its bar over its page - and the shade over the detail while it is open over it.
    let drawer = AndroidPaneView()

    /// The detail's column, its bar over the detail where the detail is a page: an arrangement brings its own bars.
    let detailColumn = AndroidPaneView()

    /// Whether the detail stands in its column: where it is a page.
    var framesDetail = false
    private let scrim = AndroidView { _ in Java.new(JavaAPI.view, JavaAPI.newView, .object(AndroidRuntime.context)) }
    private var drawerWidth = 0.0

    override init() {
        super.init()
        Java.call(scrim.reference, JavaAPI.setBackgroundColor, .int(0x6600_0000))
        Java.call(scrim.reference, JavaAPI.setAlpha, .float(0))
    }

    /// The sidebar page goes in the drawer, a detail page in its column; the detail, the shade and the drawer in the
    /// split, front last.
    @discardableResult
    override func setItems(_ items: [AndroidLayoutChild]) -> Bool {
        drawer.setItems(Array(items.prefix(1)))
        detailColumn.setItems(framesDetail ? Array(items.dropFirst().prefix(1)) : [])
        return super.setItems(items)
    }

    /// The detail as it stands in the split: its column where it has one.
    private var detailView: AndroidView? {
        framesDetail ? detailColumn : items.dropFirst().first?.view
    }

    override func heldViews() -> [AndroidView] {
        (detailView.map { [$0] } ?? []) + [scrim, drawer]
    }

    override func forgetMeasurements() {
        super.forgetMeasurements()
        drawer.forgetMeasurements()
        detailColumn.forgetMeasurements()
    }

    /// Shows or hides the sidebar: sliding over the detail, or beside it sliding on the runtime's frames, the detail
    /// following it live.
    func present(_ presented: Bool) {
        guard presented != isPresented else { return }

        isPresented = presented
        if !overlays, let slide, arranged != nil { return slide.slide(to: presented) }
        showDrawer(animated: overlays)
        if !overlays { requestLayout() }
    }

    /// The sidebar's slide beside the detail on the runtime's frames; nil before the split is in the tree.
    private(set) var slide: SidebarSlide?

    /// The layouts the detail's pages are placed with, and the detail's element: as a slide sets out, the texts in
    /// it are bound while every box follows the slide live.
    weak var layouts: TravelingLayouts?
    var detailElement: () -> MountedElement? = { nil }

    /// The bounds the split was last laid out in; how wide the sidebar stands beside the detail while it slides; and
    /// how wide it stood as the slide set out and will rest.
    private var arranged: Rect?
    private var standingPane: Double?
    private var slidesFrom: (pane: Double, to: Double)?

    /// Slides the sidebar beside the detail on `sidebarSlides`, the split mounted as `mount`: each frame the drawer
    /// stands as far in as the slide has come, the detail beside it taking every width between.
    /// Design: docs/design/host/motion.md#a-sidebar-sliding
    func slide(on sidebarSlides: SidebarSlides, mount: UInt64) {
        guard slide == nil else { return }
        let slide = SidebarSlide(slides: sidebarSlides, mount: mount, width: drawerWidth)
        slide.begin = { [weak self] shows in self?.bindWords(resting: shows) }
        slide.stand = { [weak self] pane, _ in self?.stand(pane: pane) }
        slide.rest = { [weak self] _ in
            guard let self else { return }
            standingPane = nil
            bindWords(resting: nil)
            showDrawer(animated: false)
            requestLayout()
        }
        self.slide = slide
    }

    /// As a slide sets out, binds the detail's texts: their boxes grow from the ones they stand in to the ones they
    /// will rest in - the detail laid out once where it will rest - their words laid out there from the start; as the
    /// slide rests, told nil, lets them go.
    /// Design: docs/design/host/motion.md#a-sidebar-sliding
    private func bindWords(resting shown: Bool?) {
        guard let layouts, let element = detailElement() else { return }
        guard let shown, let arranged else {
            slidesFrom = nil
            return layouts.letWordsGo()
        }
        slidesFrom = (pane: shown ? 0 : drawerWidth, to: shown ? drawerWidth : 0)
        layouts.bindWords(under: element) { placeDetail(in: arranged, beside: shown ? drawerWidth : 0) }
    }

    /// Stands the drawer `pane` in from its leading edge and lays the detail out beside it, saying how far the slide
    /// has come.
    private func stand(pane: Double) {
        guard !overlays else { return }
        standingPane = pane
        if let slidesFrom, let layouts {
            let span = slidesFrom.to - slidesFrom.pane
            layouts.roomProgress = abs(span) < 0.5 ? 1 : (pane - slidesFrom.pane) / span
        }
        let across = direction == .leftToRight ? pane - drawerWidth : drawerWidth - pane
        slide(drawer, to: across, alpha: 1, visibility: AndroidViewConstants.visible, duration: 0)
        requestLayout()
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        framesDetail ? detailColumn.contentSize(width: width, height: height) : SingleChildArithmetic.size(of: items.dropFirst().first, width: width, height: height)
    }

    /// Lays the detail and the drawer out. A layout while the drawer slides leaves it sliding; only a new room -
    /// the drawer of another width, or beside the detail rather than over it - puts it in place at once.
    override func arrange(in bounds: Rect) {
        // Design: docs/design/host/pages.md#a-sidebar-on-the-first-room
        if adaptation.room(bounds.width, breakpoint: Self.sideBySide, shown: isPresented) {
            isPresented = true
            onAdapted?()
        }
        let overlaid = bounds.width < Self.sideBySide
        let width = min(320, bounds.width * (overlaid ? 0.84 : 0.4))
        let newRoom = overlaid != overlays || width != drawerWidth
        let replaced = overlaid != overlays
        overlays = overlaid
        drawerWidth = width
        arranged = bounds
        if !overlays { slide?.columnStood(drawerWidth) }
        let beside = overlays ? 0 : standingPane ?? (isPresented ? drawerWidth : 0)

        // The sidebar and the detail each stand in the whole height, under what stands over the room; the sidebar
        // beside the detail stands apart from it by the theme's line.
        drawer.roomInsets = roomInsets
        drawer.showsEdge = !overlays
        placeDetail(in: bounds, beside: beside)
        scrim.layout(Rect(x: 0, y: 0, width: bounds.width, height: bounds.height))
        let leading = direction == .leftToRight
        drawer.layout(Rect(x: leading ? 0 : bounds.width - drawerWidth, y: 0, width: drawerWidth, height: bounds.height))
        if newRoom, overlays || slide?.target == nil { showDrawer(animated: false) }
        if replaced { onPlaced?() }
    }

    /// Lays the detail out in `bounds` beside a sidebar `beside` wide, at the edge the language starts from.
    private func placeDetail(in bounds: Rect, beside: Double) {
        let leading = direction == .leftToRight
        let room = Rect(x: leading ? beside : 0, y: 0, width: bounds.width - beside, height: bounds.height)
        if framesDetail {
            detailColumn.roomInsets = roomInsets
            detailColumn.layout(room)
        } else if let detail = items.dropFirst().first {
            (detail.view as? AndroidLayoutView)?.roomInsets = roomInsets
            detail.view.layout(SingleChildArithmetic.place(of: detail, in: room, direction: direction))
        }
    }

    /// Stands the drawer and the shade where the sidebar's state puts them. A closed drawer holds nothing the
    /// keyboard or assistive technology reaches: invisible once it has slid away, gone beside the detail. The
    /// shade takes a tap only while the drawer is open over the detail; otherwise every touch goes through it.
    /// Design: docs/design/platforms/android/pages.md#a-sidebar-view
    private func showDrawer(animated: Bool) {
        let duration = animated ? Self.slide : 0
        ground()
        let away = direction == .leftToRight ? -drawerWidth : drawerWidth
        if overlays {
            let visibility = isPresented ? AndroidViewConstants.visible : AndroidViewConstants.invisible
            slide(drawer, to: isPresented ? 0 : away, alpha: 1, visibility: visibility, duration: duration)
        } else {
            let visibility = isPresented ? AndroidViewConstants.visible : AndroidViewConstants.gone
            slide(drawer, to: isPresented ? 0 : away, alpha: 1, visibility: visibility, duration: 0)
        }

        let shaded = overlays && isPresented
        slide(scrim, to: 0, alpha: shaded ? 1 : 0, visibility: AndroidViewConstants.visible, duration: duration)
        scrim.setTapped(shaded ? { [weak self] in self?.onScrimTapped?() } : nil)
    }

    /// Stands the sidebar on what the sidebar view says of its place, or on the platform's own there.
    /// Design: docs/design/host/pages.md#a-sidebars-material
    private func ground() {
        let color = overlays ? grounds.over : grounds.beside
        Java.callStatic(
            JavaAPI.views, JavaAPI.groundSidebar, .object(drawer.reference), .bool(overlays), .bool(color != nil),
            .int(color ?? 0))
    }

    private func slide(_ view: AndroidView, to points: Double, alpha: Float, visibility: Int32, duration: Int64) {
        Java.callStatic(
            JavaAPI.views, JavaAPI.slideView, .object(view.reference),
            .float(Float(points * density)), .float(alpha), .long(duration), .int(visibility))
    }

    override func detach() {
        super.detach()
        onScrimTapped = nil
        onAdapted = nil
        onPlaced = nil
        detailElement = { nil }
    }
}
