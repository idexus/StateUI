// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// A SidebarView: libadwaita's `AdwOverlaySplitView` - the sidebar beside the detail where the window is wide, over
/// it where it is narrow - each pane a page in a frame with its own header bar, or an arrangement carrying its own.
/// Whether the sidebar shows is StateUI's binding, which the detail's toggle changes and which follows what GTK
/// shows. A window wide enough for both panes opens with the sidebar shown.
/// Design: docs/design/platforms/gtk/pages.md#a-sidebar-view
@MainActor
final class GTKSidebarView: GTKLayoutView {
    /// Whether the sidebar shows.
    private(set) var isPresented = false

    /// Whether the split stands collapsed, the sidebar over the detail.
    var isCollapsed: Bool { adw_overlay_split_view_get_collapsed(native) != 0 }

    /// What the split does when the sidebar shows or hides of its own accord - its first room, a click beside it,
    /// a swipe.
    var onPresentationChanged: ((Bool) -> Void)?

    /// Which of the panes' views are framed: a page, a tabbed view.
    var framedPanes: [Bool] = []

    /// The frames of the panes that are framed: the sidebar's, the detail's.
    private(set) var sidebarBars: GTKPageBars?
    private(set) var detailBars: GTKPageBars?

    /// The colors the sidebar stands on beside the detail and over it, as the sidebar view says them; nil for
    /// libadwaita's own sidebar.
    var grounds: (beside: GdkRGBA?, over: GdkRGBA?) = (nil, nil) {
        didSet { ground() }
    }

    /// The fill class the sidebar's widget wears, and the class the split wears for its sidebar's pane.
    private var groundClass: String?
    private var paneClass: String?

    private let split = GTKWidgetView { adw_overlay_split_view_new() }

    /// The bin the split stands in, which collapses it by the split's own room: its breakpoint stands and goes with it.
    private let bin = GTKWidgetView { adw_breakpoint_bin_new() }

    private var panes: [GTKView] = []
    private var adaptation = SidebarAdaptation()

    /// Where GNOME's applications collapse a split, in scale-independent pixels: logical pixels at the desktop's
    /// own text scale.
    private static let collapsesAt = 400.0

    override init() {
        super.init()
        split.placingLayout = self
        bin.placingLayout = self
        adw_breakpoint_bin_set_child(bin.widget.of(AdwBreakpointBin.self), split.widget)
        // The bin is as small as its room allows: the breakpoint is what shrinks the split within it.
        gtk_widget_set_size_request(bin.widget, 1, 1)
        collapseWhenNarrow()
        setChildren([bin])
        connectNotify(UnsafeMutableRawPointer(split.widget), "show-sidebar", number: number) { _, _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKSidebarView)?.sidebarMoved() }
        }
        connectNotify(UnsafeMutableRawPointer(split.widget), "collapsed", number: number) { _, _, data in
            MainActor.assumeIsolated { (GTKView.find(viewNumber(data)) as? GTKSidebarView)?.ground() }
        }
    }

    private var native: OpaquePointer { split.widget.opaque }

    /// The sidebar and the detail, each framed where it is a page.
    @discardableResult
    override func setItems(_ items: [GTKLayoutChild]) -> Bool {
        let views = items.map(\.view)
        guard views.count != panes.count || !zip(views, panes).allSatisfy({ $0 === $1 }) else { return false }

        panes = views
        for view in views { view.placingLayout = nil }
        unground()
        sidebarBars = bars(views.first, framed: framedPanes.first == true, keeping: sidebarBars)
        detailBars = bars(views.dropFirst().first, framed: framedPanes.dropFirst().first == true, keeping: detailBars)
        adw_overlay_split_view_set_sidebar(native, sidebarBars?.widget ?? views.first?.widget)
        adw_overlay_split_view_set_content(native, detailBars?.widget ?? views.dropFirst().first?.widget)
        ground()
        keepTheClosedSidebarOutOfReach()
        invalidateMeasurements()
        return true
    }

    /// Stands the sidebar on the sidebar view's color for its place - over the detail where the split is collapsed,
    /// beside it otherwise - or on libadwaita's own sidebar.
    /// Design: docs/design/host/pages.md#a-sidebars-material
    private func ground() {
        // Beside the page the pane lets the window through, as a desktop sidebar does; over it, libadwaita's own.
        swapClass(&paneClass, to: isCollapsed ? nil : GTKStyleSheet.sidebarBeside(shaded: grounds.beside == nil),
                  on: split.widget)
        guard let sidebar = adw_overlay_split_view_get_sidebar(native) else { return }
        let color = isCollapsed ? grounds.over : grounds.beside
        swapClass(&groundClass, to: color.map(GTKStyleSheet.fill), on: sidebar)
    }

    /// Takes the fill class off the sidebar's widget, while it still stands in the split.
    private func unground() {
        guard let sidebar = adw_overlay_split_view_get_sidebar(native) else { return }
        swapClass(&groundClass, to: nil, on: sidebar)
    }

    /// The split's own widget, which wears its sidebar's pane.
    var splitWidgetForTesting: GTKWidget { split.widget }

    /// The sidebar's widget, which wears its ground.
    var sidebarWidgetForTesting: GTKWidget? { adw_overlay_split_view_get_sidebar(native) }

    /// A closed sidebar takes no focus and is read by nobody: libadwaita slides it past the split's edge and keeps it
    /// shown there, where Tab and a screen reader would still reach what it holds.
    /// Design: docs/design/platforms/gtk/pages.md#a-sidebar-view
    private func keepTheClosedSidebarOutOfReach() {
        guard let sidebar = adw_overlay_split_view_get_sidebar(native) else { return }
        let shows = adw_overlay_split_view_get_show_sidebar(native) != 0
        gtk_widget_set_can_focus(sidebar, shows ? 1 : 0)
        var state = GTK_ACCESSIBLE_STATE_HIDDEN
        var hidden = GValue()
        g_value_init(&hidden, g_type_from_name("gboolean"))
        g_value_set_boolean(&hidden, shows ? 0 : 1)
        gtk_accessible_update_state_value(OpaquePointer(sidebar), 1, &state, &hidden)
        g_value_unset(&hidden)
    }

    /// A frame around `view`, the one it stands in already where it does.
    private func bars(_ view: GTKView?, framed: Bool, keeping kept: GTKPageBars?) -> GTKPageBars? {
        guard let view, framed else { return nil }
        return kept?.page === view ? kept : GTKPageBars(page: view)
    }

    /// Shows or hides the sidebar, as the program's move.
    func present(_ shows: Bool) {
        isPresented = shows
        ProgramWrite.perform { adw_overlay_split_view_set_show_sidebar(native, shows ? 1 : 0) }
    }

    /// The sidebar showed or hid: out of reach while closed, its slide beside the detail followed, and said where it
    /// was not the program's move.
    private func sidebarMoved() {
        keepTheClosedSidebarOutOfReach()
        let shows = adw_overlay_split_view_get_show_sidebar(native) != 0
        followSlide(to: shows)
        guard !ProgramWrite.isWriting, shows != isPresented else { return }
        isPresented = shows
        onPresentationChanged?(shows)
    }

    /// Collapses the split in a room narrower than 400sp, as GNOME's applications do - a breakpoint of the bin it
    /// stands in, which measures the split's own room.
    /// Design: docs/design/platforms/gtk/pages.md#a-sidebar-view
    private func collapseWhenNarrow() {
        let breakpoint = adw_breakpoint_new(adw_breakpoint_condition_parse("max-width: \(Int(Self.collapsesAt))sp"))!
        var collapsed = GValue()
        g_value_init(&collapsed, g_type_from_name("gboolean"))
        g_value_set_boolean(&collapsed, 1)
        adw_breakpoint_add_setter(breakpoint, split.widget.of(GObject.self), "collapsed", &collapsed)
        g_value_unset(&collapsed)
        adw_breakpoint_bin_add_breakpoint(bin.widget.of(AdwBreakpointBin.self), breakpoint)
        self.breakpoint = breakpoint
    }

    /// The breakpoint collapsing the split, held until it goes: the bin takes none of it, and keeps it past its own
    /// end unless it is taken off.
    private var breakpoint: OpaquePointer?

    /// The breakpoint - what a test watches go with the split.
    var breakpointForTesting: OpaquePointer? { breakpoint }

    /// The host's one adaptation (`SidebarAdaptation`): a split first given room wide enough for both panes opens
    /// with its sidebar shown, and says so - once GTK has laid the frame out, not inside its allocation.
    private func adaptToFirstRoom(width: Double) {
        guard adaptation.room(width, breakpoint: Self.breakpoint, shown: isPresented) else { return }
        GTKRuntime.afterLayout { [weak self] in
            guard let self, !isPresented else { return }
            present(true)
            onPresentationChanged?(true)
        }
    }

    /// The breakpoint in logical pixels: a scale-independent pixel follows the desktop's text scale.
    private static var breakpoint: Double {
        collapsesAt * GTKEnvironment.textScale
    }

    override func contentSize(width: Double?, height: Double? = nil) -> Size {
        split.measure(width: width, height: height)
    }

    override func arrange(in bounds: Rect) {
        bin.layout(bounds)
        adaptToFirstRoom(width: bounds.width)
        if sliding == nil, !isCollapsed, let detail = detailWidget, gtk_widget_get_width(detail) > 0 {
            detailRoom.stood(
                Double(gtk_widget_get_width(detail)), in: Double(gtk_widget_get_width(split.widget)), shown: isPresented)
        }
    }

    /// The layouts the detail's pages are placed with, and the detail's element: as the sidebar slides beside the
    /// detail, the texts in it are bound while every box follows the slide live.
    weak var layouts: TravelingLayouts?
    var detailElement: () -> MountedElement? = { nil }

    /// Where the detail rests, the sidebar shown and folded, in the split as it stands.
    private var detailRoom = DetailRoom()

    /// The detail's width as the slide set out and the width it rests at, while the sidebar slides beside it.
    private var sliding: (from: Double, to: Double)?

    /// The tick following the slide on GTK's frames; nought while none does.
    private var tick: guint = 0

    /// The widget the detail stands in: its frame, else its view's.
    private var detailWidget: GTKWidget? {
        detailBars?.widget ?? panes.dropFirst().first?.widget
    }

    /// As the sidebar sets out beside the detail, binds the texts of the detail's visible page - their boxes growing
    /// from the ones they stand in to the ones they rest in, the page laid out once where it rests - and follows the
    /// slide frame by frame; over the detail, where its room stays, nothing.
    /// Design: docs/design/platforms/gtk/pages.md#a-sidebar-view
    private func followSlide(to shows: Bool) {
        guard let layouts, !isCollapsed, let element = detailElement(), let detail = detailWidget,
              let content = element.visiblePage?.arrangedChildren.first?.gtk.view as? GTKPanelView
        else { return }
        let from = Double(gtk_widget_get_width(detail))
        let room = Double(gtk_widget_get_width(split.widget))
        let to = detailRoom.width(in: room, shown: shows, column: shows ? sidebarWidth(in: room) : 0)
        guard from > 0, abs(to - from) >= 0.5 else { return }
        sliding = (from: from, to: to)
        let place = content.placedFrame
        layouts.bindWords(under: element) {
            GTKView.allocating += 1
            defer { GTKView.allocating -= 1 }
            content.allocate(width: max(0, place.width + to - from), height: place.height)
        }
        gtk_widget_queue_allocate(content.widget)
        guard tick == 0 else { return }
        tick = gtk_widget_add_tick_callback(split.widget, { _, _, data in
            MainActor.assumeIsolated {
                (GTKView.find(viewNumber(data)) as? GTKSidebarView)?.slideStep() == true ? 1 : 0
            }
        }, UnsafeMutableRawPointer(bitPattern: Int(number)), nil)
    }

    /// One frame of the slide: how far it has come by the detail's width; false - its words let go - once the
    /// detail stands where it rests, or the split collapsed.
    private func slideStep() -> Bool {
        guard let sliding, let layouts, !isCollapsed, let detail = detailWidget else { return slideRests() }
        let width = Double(gtk_widget_get_width(detail))
        let span = sliding.to - sliding.from
        layouts.roomProgress = abs(span) < 0.5 ? 1 : (width - sliding.from) / span
        return abs(width - sliding.to) < 0.5 ? slideRests() : true
    }

    /// The slide rests: the words let go, measured again where they stand.
    private func slideRests() -> Bool {
        sliding = nil
        tick = 0
        layouts?.letWordsGo()
        return false
    }

    /// The sidebar's width beside the detail in a split `room` wide, as libadwaita gives it: its share of the room,
    /// between its least and its most.
    private func sidebarWidth(in room: Double) -> Double {
        let unit = adw_overlay_split_view_get_sidebar_width_unit(native)
        let least = adw_length_unit_to_px(unit, adw_overlay_split_view_get_min_sidebar_width(native), nil)
        let most = adw_length_unit_to_px(unit, adw_overlay_split_view_get_max_sidebar_width(native), nil)
        return min(max(room * adw_overlay_split_view_get_sidebar_width_fraction(native), least), most)
    }

    isolated deinit {
        guard let breakpoint else { return }
        adw_breakpoint_bin_remove_breakpoint(bin.widget.of(AdwBreakpointBin.self), breakpoint)
        g_object_unref(UnsafeMutableRawPointer(breakpoint))
    }

    override func detach() {
        super.detach()
        if tick != 0 { gtk_widget_remove_tick_callback(split.widget, tick) }
        tick = 0
        sliding = nil
        onPresentationChanged = nil
    }
}
