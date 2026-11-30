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

    /// How long the drawer slides, in milliseconds.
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

    /// Whether the user asks for less motion: the sidebar beside the detail then shows and hides at once.
    private let reducesMotion: () -> Bool

    init(reducesMotion: @escaping () -> Bool = { false }) {
        self.reducesMotion = reducesMotion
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

    /// Shows or hides the sidebar: sliding over the detail, or beside it moving in or out as the detail narrows or
    /// widens.
    func present(_ presented: Bool) {
        guard presented != isPresented else { return }

        isPresented = presented
        if !overlays { moveDetail() }
        showDrawer(animated: overlays || !reducesMotion())
        if !overlays { invalidateMeasurements() }
    }

    /// Begins Android's transition over the detail's bounds the next frame lays out, on the easing and length the
    /// sidebar beside it slides on - the detail's own: its bar changes in place.
    /// Design: docs/design/platforms/android/pages.md#a-sidebar-view
    private func moveDetail() {
        guard !reducesMotion(), let detail = detailView else { return }
        let transitions = Java.new(JavaAPI.transitionSet, JavaAPI.newTransitionSet)
        let easing = Java.new(
            JavaAPI.pathInterpolator, JavaAPI.newPathInterpolator, .float(0.4), .float(0), .float(0.2), .float(1))
        Java.release(local: Java.callObject(
            transitions.reference, JavaAPI.setTransitionsInterpolator, .object(easing.reference)))
        Java.release(local: Java.callObject(transitions.reference, JavaAPI.setTransitionsDuration, .long(Self.slide)))
        let bounds = Java.new(JavaAPI.changeBounds, JavaAPI.newChangeBounds)
        Java.release(local: Java.callObject(transitions.reference, JavaAPI.addTransition, .object(bounds.reference)))
        Java.release(local: Java.callObject(
            transitions.reference, JavaAPI.addTransitionTarget, .object(detail.outermost)))
        Java.callStatic(
            JavaAPI.transitionManager, JavaAPI.beginDelayedTransition, .object(reference), .object(transitions.reference))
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
        let beside = !overlays && isPresented ? drawerWidth : 0
        // The drawer stands at the edge the language starts from, the detail beside it.
        let leading = direction == .leftToRight

        // The sidebar and the detail each stand in the whole height, under what stands over the room; the sidebar
        // beside the detail stands apart from it by the theme's line.
        drawer.roomInsets = roomInsets
        drawer.showsEdge = !overlays
        let room = Rect(x: leading ? beside : 0, y: 0, width: bounds.width - beside, height: bounds.height)
        if framesDetail {
            detailColumn.roomInsets = roomInsets
            detailColumn.layout(room)
        } else if let detail = items.dropFirst().first {
            (detail.view as? AndroidLayoutView)?.roomInsets = roomInsets
            detail.view.layout(SingleChildArithmetic.place(of: detail, in: room, direction: direction))
        }
        scrim.layout(Rect(x: 0, y: 0, width: bounds.width, height: bounds.height))
        drawer.layout(Rect(x: leading ? 0 : bounds.width - drawerWidth, y: 0, width: drawerWidth, height: bounds.height))
        if newRoom { showDrawer(animated: false) }
        if replaced { onPlaced?() }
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
            // Beside the detail it comes in from its leading edge by its own width, or goes out there, as the
            // detail's bounds move.
            let (from, to) = isPresented ? (away, 0.0) : (0.0, away)
            Java.callStatic(
                JavaAPI.views, JavaAPI.slideViewAcross, .object(drawer.reference), .float(Float(from * density)),
                .float(Float(to * density)), .long(duration),
                .int(isPresented ? AndroidViewConstants.visible : AndroidViewConstants.gone))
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
    }
}
