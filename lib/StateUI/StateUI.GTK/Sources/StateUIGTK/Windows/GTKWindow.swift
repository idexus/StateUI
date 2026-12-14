// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
import CStateUIGTK

/// An application window of libadwaita, showing a page in a frame of its own - its header bar the window's title
/// bar - or an arrangement whose pages carry theirs; presented the first time it shows something.
/// Design: docs/design/platforms/gtk/runtime.md#the-window
@MainActor
final class GTKWindow {
    /// The `AdwApplicationWindow`, held until this is released.
    let widget: GTKWidget

    /// The number its signals carry to the runtime, one across the process.
    let number: Int64

    /// Whether the window has closed - the user's close or the tree's.
    private(set) var isClosed = false

    /// The title last given; nil before the first.
    private var title: String??

    /// The class painting the window behind its pages; nil for libadwaita's own.
    private var backgroundClass: String?

    /// Paints the window behind its pages in `value`'s color; libadwaita's own where it is nil.
    func setBackground(_ value: MemberValue?) {
        let wanted = GTKBrush(value).firstColor.map(GTKStyleSheet.fill)
        guard wanted != backgroundClass else { return }
        if let backgroundClass { gtk_widget_remove_css_class(widget, backgroundClass) }
        if let wanted { gtk_widget_add_css_class(widget, wanted) }
        backgroundClass = wanted
    }

    /// The view the window shows: a page's, or an arrangement's.
    private(set) var content: GTKView?

    /// The frame a page shown by itself stands in; nil while the window shows an arrangement.
    private(set) var pageBars: GTKPageBars?

    /// The layers the window's content and its overlays stand in.
    private let layers: GTKWidget

    /// What the window lays over its page, under its sheets; empty for nothing.
    private(set) var overlays: [GTKView] = []

    private var presented = false

    /// Whether its scene hides it.
    private(set) var isHidden = false

    init(application: UnsafeMutablePointer<GtkApplication>) {
        widget = adw_application_window_new(application)!
        g_object_ref(widget)
        number = HostNumbers.next()
        gtk_window_set_default_size(widget.of(GtkWindow.self), 560, 440)
        // GNOME's smallest window, which a window that adapts to its width must say.
        gtk_widget_set_size_request(widget, 360, 294)
        layers = gtk_overlay_new()!
        g_object_ref_sink(layers)
        adw_application_window_set_content(widget.of(AdwApplicationWindow.self), layers)
        hearItsLife()
    }

    /// The widget the user last typed into in the window - a text or a text view - which an Edit menu's own entries act
    /// on, since its popover takes the focus; GTK clears it as the widget goes.
    private let typing: UnsafeMutablePointer<gpointer?> = {
        let slot = UnsafeMutablePointer<gpointer?>.allocate(capacity: 1)
        slot.initialize(to: nil)
        return slot
    }()

    /// The widget the user last typed into in the window; nil where none stands now.
    var typed: GTKWidget? {
        typing.pointee?.assumingMemoryBound(to: GtkWidget.self)
    }

    /// Keeps the widget the window's focus moved to, where the user types into it, its input method bound first.
    func noteTyping() {
        guard let focus = gtk_root_get_focus(widget.opaque), GTKShortcuts.types(into: focus),
              UnsafeMutableRawPointer(focus) != typing.pointee
        else { return }
        GTKInputMethod.bind(for: focus)
        forgetTyping()
        typing.pointee = UnsafeMutableRawPointer(focus)
        g_object_add_weak_pointer(focus.of(GObject.self), typing)
    }

    /// Lets go of the widget kept, which then clears no slot as it goes.
    private func forgetTyping() {
        guard let held = typing.pointee else { return }
        g_object_remove_weak_pointer(held.assumingMemoryBound(to: GObject.self), typing)
        typing.pointee = nil
    }

    /// A window let go of tells nobody it went: its handlers leave before GTK destroys it.
    isolated deinit {
        forgetTyping()
        typing.deallocate()
        let data = UnsafeMutableRawPointer(bitPattern: Int(number))
        g_signal_handlers_disconnect_matched(UnsafeMutableRawPointer(widget), STATEUI_SIGNAL_MATCH_DATA, 0, 0, nil, nil, data)
        if let surface = gtk_native_get_surface(widget.opaque) {
            g_signal_handlers_disconnect_matched(UnsafeMutableRawPointer(surface), STATEUI_SIGNAL_MATCH_DATA, 0, 0, nil, nil, data)
        }
        gtk_window_destroy(widget.of(GtkWindow.self))
        g_object_unref(layers)
        g_object_unref(widget)
    }

    /// Tells the runtime the window's life as GTK tells it: going, active or not, minimized or not.
    /// Design: docs/design/platforms/gtk/runtime.md#a-windows-life
    private func hearItsLife() {
        let window = UnsafeMutableRawPointer(widget)
        // The close button and Alt+F4 ask to close; GTK closes the window unless the answer stops it.
        connectAnswering(window, "close-request", number: number) { _, data in
            let closes = MainActor.assumeIsolated {
                GTKRuntime.shared?.windowCloseRequested(number: viewNumber(data)) ?? true
            }
            return closes ? 0 : 1
        }
        connectNotify(window, "is-active", number: number) { _, _, data in
            MainActor.assumeIsolated { GTKRuntime.shared?.windowStateChanged(number: viewNumber(data)) }
        }
        connectNotify(window, "focus-widget", number: number) { _, _, data in
            MainActor.assumeIsolated {
                GTKRuntime.shared?.windows.first { $0.window.number == viewNumber(data) }?.window.noteTyping()
                GTKRuntime.shared?.focusMoved(number: viewNumber(data))
            }
        }
        connectSignal(window, "realize", number: number) { window, data in
            guard let native = window, let surface = gtk_native_get_surface(OpaquePointer(native)) else { return }
            connectNotify(UnsafeMutableRawPointer(surface), "state", number: viewNumber(data)) { _, _, data in
                MainActor.assumeIsolated { GTKRuntime.shared?.windowStateChanged(number: viewNumber(data)) }
            }
            // Laid out at a new size, each page's header bar stands its groups for the room it was given, and the
            // window's sheets take the room it gives.
            let laidOut: GTKSizeHandler = { _, _, _, data in
                MainActor.assumeIsolated {
                    GTKPageBars.fitBars()
                    GTKRuntime.shared?.windows.first { $0.window.number == viewNumber(data) }?.fitSheets()
                }
            }
            connectSignal(UnsafeMutableRawPointer(surface), "layout", number: viewNumber(data), laidOut)
            // After GTK lays the window out in a frame, what reads a frame says where it stands, and what that
            // changes is laid out again before the frame is drawn: the frame clock repeats its layout for it.
            // Design: docs/design/host/runtime.md#where-a-view-stands
            if let clock = gtk_widget_get_frame_clock(native.assumingMemoryBound(to: GtkWidget.self)) {
                connectSignal(UnsafeMutableRawPointer(clock), "layout", number: viewNumber(data)) { clock, data in
                    guard let clock else { return }
                    MainActor.assumeIsolated { GTKWindow.reportLaidOut(OpaquePointer(clock), window: viewNumber(data)) }
                }
            }
        }
    }

    /// The frame each window's readers last said where they stand in, by the window's number - a window gone
    /// forgotten.
    private static var reported: [Int64: Int64] = [:]

    /// The frame the readers of the window numbered `number` last said where they stand in; nil for a window gone
    /// or one laid out in no frame yet - what a test reads.
    static func reportedFrame(of number: Int64) -> Int64? { reported[number] }

    /// Lets what reads a frame say where it stands, once a frame of `clock`, the clock of the window numbered
    /// `window`: the layout that what they say changes repeats once, and ends.
    static func reportLaidOut(_ clock: OpaquePointer, window: Int64) {
        let frame = Int64(gdk_frame_clock_get_frame_counter(clock))
        guard reported[window] != frame else { return }
        reported[window] = frame
        _ = GTKRuntime.shared?.runtime.frames.reportLaidOut()
    }

    /// Whether the window is active and whether it stands minimized, as it last told them.
    private var told: (active: Bool, minimized: Bool)?

    /// Whether the window's activity or its minimizing changed since it last told them - a surface tells every
    /// change of its state, its tiling and its focus among them; noted as told.
    func statesChanged() -> Bool {
        let now = (active: isActive, minimized: isMinimized)
        defer { told = now }
        return told.map { $0 != now } ?? true
    }

    /// Whether the user is in the window now.
    var isActive: Bool {
        gtk_window_is_active(widget.of(GtkWindow.self)) != 0
    }

    /// Whether the window stands minimized, where the desktop says so - a Wayland desktop says nothing of it.
    var isMinimized: Bool {
        guard let surface = gtk_native_get_surface(widget.opaque),
              g_type_check_instance_is_a(UnsafeMutablePointer<GTypeInstance>(surface), gdk_toplevel_get_type()) != 0
        else { return false }
        return gdk_toplevel_get_state(surface).rawValue & GDK_TOPLEVEL_STATE_MINIMIZED.rawValue != 0
    }

    /// The window's name, to the desktop - its switcher, its dock; nil for none.
    func setTitle(_ title: String?) {
        guard self.title != .some(title) else { return }
        self.title = .some(title)
        gtk_window_set_title(widget.of(GtkWindow.self), title)
    }

    /// The size the tree asks the window for, each side alone; a window already open takes it too. Its place is the
    /// desktop's: GNOME places its windows itself.
    /// Design: docs/design/platforms/gtk/runtime.md#a-windows-frame
    func request(_ frame: WindowFrameRequest) {
        guard frame.width != nil || frame.height != nil else { return }
        var current: (width: Int32, height: Int32) = (0, 0)
        gtk_window_get_default_size(widget.of(GtkWindow.self), &current.width, &current.height)
        // A size GTK's 32-bit pixels cannot hold leaves the window's own.
        gtk_window_set_default_size(
            widget.of(GtkWindow.self), frame.width.flatMap { GeometryArithmetic.pixels($0, rounding: .down) } ?? current.width,
            frame.height.flatMap { GeometryArithmetic.pixels($0, rounding: .down) } ?? current.height)
    }

    /// How small the user may make the window; GNOME's smallest where the element says none. GTK bounds no window
    /// from above.
    func bound(_ limits: WindowSizeLimits) {
        gtk_widget_set_size_request(
            widget, limits.minimumWidth.flatMap { GeometryArithmetic.pixels($0, rounding: .down) } ?? 360,
            limits.minimumHeight.flatMap { GeometryArithmetic.pixels($0, rounding: .down) } ?? 294)
    }

    /// Hides the window while its scene hides it, and shows it again.
    func setHidden(_ hidden: Bool) {
        guard hidden != isHidden else { return }
        isHidden = hidden
        if presented { gtk_widget_set_visible(widget, hidden ? 0 : 1) } else if !hidden, content != nil { firstPresent() }
    }

    /// Shows `view` as the window's content, as it stands: an arrangement whose pages carry their header bars.
    func show(_ view: GTKView?) {
        guard view !== content || pageBars != nil else { return }
        content = view
        pageBars = nil
        setContent(view?.widget)
    }

    /// Shows `page` in a frame of its own, whose header bar is the window's title bar.
    func show(page: GTKView?) {
        guard page !== content || pageBars == nil else { return }
        content = page
        pageBars = page.map { GTKPageBars(page: $0) }
        setContent(pageBars?.widget)
    }

    /// Lays `views` over the page, where it stands, and under the sheets, the first lowest; none takes them away.
    /// Design: docs/design/platforms/gtk/pages.md#the-windows-overlays
    func showOverlays(_ views: [GTKView]) {
        guard !views.elementsEqual(overlays, by: ===) else { return }
        for leaving in overlays { gtk_overlay_remove_overlay(layers.opaque, leaving.widget) }
        overlays = views
        for view in views { gtk_overlay_add_overlay(layers.opaque, view.widget) }
    }

    private func setContent(_ widget: GTKWidget?) {
        gtk_overlay_set_child(layers.opaque, widget)
        if widget != nil, !isHidden { firstPresent() }
    }

    /// Shows the window the first time it has something to show and its scene shows it.
    private func firstPresent() {
        guard !presented else { return }
        presented = true
        present()
    }

    /// Brings the window forward.
    func present() {
        gtk_window_present(widget.of(GtkWindow.self))
    }

    /// Closes the window as the tree or the host does: nobody hears it as the user's.
    func close() {
        Self.reported[number] = nil
        isClosed = true
        gtk_window_close(widget.of(GtkWindow.self))
    }

    /// The window went - the user closed it: it closes nothing more.
    func closed() {
        Self.reported[number] = nil
        isClosed = true
    }
}
