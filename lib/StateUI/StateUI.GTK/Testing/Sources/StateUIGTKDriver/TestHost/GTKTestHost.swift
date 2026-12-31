// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
import StateUIConformance
import XCTest

/// The test thread as GTK's: libadwaita started once, and an application registered for the windows, with no
/// loop of GLib's running a test.
@MainActor
enum GTKTestHost {
    /// The application every test's windows belong to.
    static let application: UnsafeMutablePointer<GtkApplication> = {
        // Every test opens a window of its own; GTK's GL renderer takes 0.65 s to close one, the cairo one none.
        g_setenv("GSK_RENDERER", "cairo", 0)
        adw_init()
        // GTK's own animations - a dialog closing - wait on frames a window behind another never gets.
        var animates = GValue()
        g_value_init(&animates, g_type_from_name("gboolean"))
        g_value_set_boolean(&animates, 0)
        g_object_set_property(
            gtk_settings_get_default().map { UnsafeMutablePointer<GObject>($0) }, "gtk-enable-animations", &animates)
        g_value_unset(&animates)
        let application = adw_application_new("dev.stateui.GTKTests", STATEUI_APPLICATION_NON_UNIQUE)!
        precondition(
            g_application_register(application.of(GApplication.self), nil, nil) != 0,
            "the test application could not register")
        return application.of(GtkApplication.self)
    }()

    /// The package's Tests/Resources/Images.
    static let pictures: String = {
        var path = #filePath
        for _ in 0..<4 { path = String(path[..<(path.lastIndex(of: "/") ?? path.endIndex)]) }
        return path + "/Tests/Resources/Images"
    }()

    /// The window a bare host's root stands in, made once.
    static let window = GTKWindow(application: application)

    /// Lays `window` out now, at its surface's size: the surface's `layout` signal, which the frame clock raises
    /// in a frame's layout. A window a test opens may stand behind another, where the desktop draws it no frames,
    /// so a test lays out without waiting for one.
    static func layOut(_ window: GTKWidget) {
        guard let surface = gtk_native_get_surface(window.opaque) else { return pump(0.05) }
        layOut(window, width: gdk_surface_get_width(surface), height: gdk_surface_get_height(surface))
    }

    /// Lays `window` out at `width` by `height`, as the desktop lays out a window the user narrowed: below what it
    /// holds asks for, where a breakpoint lets it stand narrower.
    static func layOut(_ window: GTKWidget, width: Int32, height: Int32) {
        guard let surface = gtk_native_get_surface(window.opaque) else { return pump(0.05) }
        guard width > 0, height > 0 else { return pump(0.05) }

        var values = [GValue](repeating: GValue(), count: 3)
        g_value_init(&values[0], gdk_surface_get_type())
        g_value_set_object(&values[0], UnsafeMutableRawPointer(surface))
        g_value_init(&values[1], g_type_from_name("gint"))
        g_value_set_int(&values[1], width)
        g_value_init(&values[2], g_type_from_name("gint"))
        g_value_set_int(&values[2], height)
        values.withUnsafeMutableBufferPointer { values in
            g_signal_emitv(values.baseAddress, g_signal_lookup("layout", gdk_surface_get_type()), 0, nil)
            for index in values.indices { g_value_unset(&values[index]) }
        }
    }

    /// Emits `signal` of `instance` as GTK does, handing it `numbers` in order - each parameter an integer, an
    /// enumeration's case or a double - and `words` for a parameter of words; nothing for one GTK hands by address.
    static func emit(_ instance: OpaquePointer, _ signal: String, _ numbers: [Double] = [], words: String? = nil) {
        let type = UnsafeMutablePointer<GTypeInstance>(instance).pointee.g_class.pointee.g_type
        let id = g_signal_lookup(signal, type)
        precondition(id != 0, "no signal \(signal)")
        var query = GSignalQuery()
        g_signal_query(id, &query)

        var values = [GValue](repeating: GValue(), count: Int(query.n_params) + 1)
        g_value_init(&values[0], type)
        g_value_set_object(&values[0], UnsafeMutableRawPointer(instance))
        for index in 0..<Int(query.n_params) {
            let parameter = query.param_types[index] & ~GType(1)
            g_value_init(&values[index + 1], parameter)
            let number = index < numbers.count ? numbers[index] : 0
            switch g_type_fundamental(parameter) {
            case g_type_from_name("gint"): g_value_set_int(&values[index + 1], Int32(number))
            case g_type_from_name("guint"): g_value_set_uint(&values[index + 1], UInt32(number))
            case g_type_from_name("gdouble"): g_value_set_double(&values[index + 1], number)
            case g_type_from_name("GEnum"): g_value_set_enum(&values[index + 1], Int32(number))
            case g_type_from_name("gchararray"): g_value_set_string(&values[index + 1], words)
            default: break
            }
        }
        values.withUnsafeMutableBufferPointer { values in
            g_signal_emitv(values.baseAddress, id, 0, nil)
            for index in values.indices { g_value_unset(&values[index]) }
        }
    }

    /// Turns GLib's loop for `seconds`: a window's first frame, and the layout GTK does on it.
    static func pump(_ seconds: Double = 0.2) {
        let end = g_get_monotonic_time() + gint64(seconds * 1_000_000)
        repeat {
            while g_main_context_iteration(nil, 0) != 0 {}
            g_usleep(2_000)
        } while g_get_monotonic_time() < end
    }

    /// Turns GLib's loop one source at a time until `done` holds, at most `seconds` - a frame's phases run between
    /// two looks - and says whether it does.
    static func pump(until done: () -> Bool, within seconds: Double = 2) -> Bool {
        let end = g_get_monotonic_time() + gint64(seconds * 1_000_000)
        while !done() {
            guard g_get_monotonic_time() < end else { return false }
            if g_main_context_iteration(nil, 0) == 0 { g_usleep(2_000) }
        }
        return true
    }
}

extension XCTestCase {
    /// Runs `body` as the main actor's on the test thread, which holds GTK and is claimed as the UI thread first.
    func onUIThread<Result: Sendable>(_ body: @MainActor () throws -> Result) rethrows -> Result {
        CoreLink().claimUIThread()
        return try MainActor.assumeIsolated(body)
    }
}

extension GTKRuntime {
    /// A host showing `page` in a window of its own, laid out, on `clock` where one is given: a first launch, which
    /// finds nothing an earlier host kept.
    static func running(
        clock: DriverClock? = nil, reducesMotion: Bool = false, @ViewBuilder _ page: @escaping @MainActor () -> any View
    ) -> GTKRuntime {
        let application = OneWindowApplication(page: page)
        return running(clock: clock, reducesMotion: reducesMotion, application: { application })
    }

    /// A host running `application`, its windows laid out, on `clock` where one is given: a first launch, which finds
    /// nothing an earlier host kept - or, `keeping`, a launch after the last, which finds what it kept.
    static func running(
        clock: DriverClock? = nil, reducesMotion: Bool = false, keeping: Bool = false,
        application: @escaping @MainActor () -> any Application
    ) -> GTKRuntime {
        Renderer.shared.setApplication(application())
        let host = replacing(clock: clock, reducesMotion: reducesMotion)
        if !keeping {
            unlink(GTKKeptValues.file(for: host.applicationID))
            unlink(GTKKeptValues.scenesFile(for: host.applicationID))
        }
        host.start()
        GTKTestHost.pump(0.02)
        host.layOut()
        return host
    }

    /// A host whose tree takes only what a test applies; its root stands in the test's window. The core's own
    /// render is taken and set aside, so no frame renders the core's tree over the test's.
    static func bare(clock: DriverClock? = nil, reducesMotion: Bool = false) -> GTKRuntime {
        let host = replacing(clock: clock, reducesMotion: reducesMotion)
        _ = host.runtime.core.render(baseline: 0)
        return host
    }

    /// A host in place of the one before it, which leaves; its window closes.
    private static func replacing(clock: DriverClock?, reducesMotion: Bool) -> GTKRuntime {
        GTKPictures.folder = GTKTestHost.pictures
        GTKKeptValues.folder = GTKTestHost.keptFolder
        shared?.finish()
        GTKTestHost.window.show(nil)

        let host = GTKRuntime(
            application: GTKTestHost.application, clock: clock.map { clock in { clock.now } },
            reducesMotion: { reducesMotion })
        shared = host
        return host
    }

    /// Ends this test host without changing its kept values or another host's windows.
    func finish() {
        runtime.tree.root?.leave()
        runtime.toolkit = nil
        frameClock.held = false
        frameClock.widget = nil
        if Self.shared === self { Self.shared = nil }
        for controller in windows { controller.window.close() }
    }

    /// Applies `patch` as one message, as a render does - complete where it describes another root than the one
    /// standing, a change of that root otherwise - and stands the root in the test's window.
    func apply(_ patch: HostPatch) {
        runtime.intake.take(patch, generation: runtime.intake.baseline &+ 1) {
            runtime.tree.apply($0, complete: !runtime.tree.holdsRoot(of: $0))
        }
        let root = (runtime.tree.root?.native as? GTKElement)?.view
        guard GTKTestHost.window.content !== root else { return }
        GTKTestHost.window.show(root)
        GTKTestHost.pump()
        layOut()
    }

    /// The view of the element keyed `id`.
    func view(id: ElementID) -> GTKView? {
        (runtime.tree.root?.first(id: id)?.native as? GTKElement)?.view
    }

    /// One display frame at the clock's time, then the layout GTK runs in it - and again where what a reader of a frame
    /// said changed it, as the frame clock repeats it (`GTKWindow.reportLaidOut`).
    func frame() {
        runtime.displayCycle.frame(now: frameClock.now())
        layOut()
        if runtime.frames.reportLaidOut() { layOut() }
    }

    /// Runs GTK's layout of the shown window now.
    func layOut() {
        GTKTestHost.layOut((window ?? GTKTestHost.window).widget)
    }

    /// Steps until `done` holds, at most 150 steps.
    func settle(until done: () -> Bool) {
        for _ in 0..<150 {
            if done() { return }
            step()
        }
    }

    /// One step as a shown window's frame clock takes it: GTK's layout of what waits for one, then GLib's loop a
    /// moment - what waits for the layout among it - a handler resumed on the pool back on the UI thread's queue, a
    /// turn, and a display frame while something asks for one. A window behind another gets no frames from the
    /// desktop.
    func step() {
        layOut()
        GTKTestHost.pump(0.01)
        _ = runtime.core.runJobs()
        runtime.pump.turn()
        if frameClock.held { frame() }
    }

    /// The window's name, as GTK holds it.
    var windowTitle: String? {
        guard let window, let title = gtk_window_get_title(window.widget.of(GtkWindow.self)) else { return nil }
        return String(cString: title)
    }

    /// Every view of `type` in the tree, in order.
    func views<Native: GTKView>(_ type: Native.Type) -> [Native] {
        guard let root = runtime.tree.root else { return [] }
        return Self.views(type, in: root)
    }

    private static func views<Native: GTKView>(_ type: Native.Type, in element: MountedElement) -> [Native] {
        let own = ((element.native as? GTKElement)?.view as? Native).map { [$0] } ?? []
        return own + element.children.flatMap { views(type, in: $0) }
    }
}

extension GTKView {
    /// Where GTK laid the widget out, rounded to whole pixels.
    var frame: (x: Double, y: Double, width: Double, height: Double) {
        let frame = laidOutFrame
        return (frame.x.rounded(), frame.y.rounded(), frame.width.rounded(), frame.height.rounded())
    }

    /// One step of the opacity GTK keeps, in 256 steps.
    static let opacityStep = 1.0 / 255

    /// The opacity GTK draws the widget at.
    var drawnOpacity: Double {
        gtk_widget_get_opacity(widget)
    }

    /// Where GTK draws the widget's own point `point`, in its parent's coordinates.
    func drawn(_ point: (x: Double, y: Double)) -> (x: Double, y: Double) {
        var from = graphene_point_t(x: Float(point.x), y: Float(point.y))
        var to = graphene_point_t()
        _ = gtk_widget_compute_point(widget, gtk_widget_get_parent(widget), &from, &to)
        return (Double(to.x), Double(to.y))
    }
}

extension GTKView {
    /// The colors GTK draws the widget in at `points`, in its own coordinates, as premultiplied ARGB.
    func pixels(at points: [(Double, Double)]) -> [UInt32] {
        GTKTestHost.pixels(of: widget, at: points)
    }
}

extension GTKTestHost {
    /// The colors GTK draws `widget` in at `points`, in its own coordinates, as premultiplied ARGB: the widget
    /// drawn afresh from its parent, as a frame's paint draws it, and rendered by its window's renderer.
    static func pixels(of widget: GTKWidget, at points: [(Double, Double)]) -> [UInt32] {
        guard let frame = drawing(of: widget, at: points), frame.count == points.count else {
            XCTFail("GTK could not draw the requested pixels")
            return []
        }
        return frame
    }

    /// An empty frame waits for layout. A missing frame reports a rendering failure.
    static func drawing(
        of widget: GTKWidget, at points: [(Double, Double)], type: NodeType? = nil, scale: Int = 1
    ) -> [UInt32]? {
        // The widget's whole box includes CSS padding and border.
        var own = graphene_rect_t()
        _ = gtk_widget_compute_bounds(widget, widget, &own)
        let frame = DrawingFrame(width: Double(own.size.width.rounded()), height: Double(own.size.height.rounded()))
        let width = Int(own.size.width.rounded()) * scale
        let height = Int(own.size.height.rounded()) * scale
        if let type, !frame.covers(points.map { Point(x: $0.0, y: $0.1) }, of: type) { return [] }
        var bounds = graphene_rect_t()
        guard width > 0, height > 0, let parent = gtk_widget_get_parent(widget),
              gtk_widget_compute_bounds(widget, parent, &bounds) != 0,
              let native = gtk_widget_get_native(widget), let renderer = gtk_native_get_renderer(native)
        else { return [] }
        guard gtk_widget_get_mapped(widget) != 0 else { return [] }
        let snapshot = gtk_snapshot_new()
        if scale != 1 { gtk_snapshot_scale(snapshot, Float(scale), Float(scale)) }
        var clear = GdkRGBA()
        gtk_snapshot_append_color(snapshot, &clear, &bounds)
        gtk_widget_snapshot_child(parent, widget, snapshot)
        guard let node = gtk_snapshot_free_to_node(snapshot) else { return nil }
        defer { gsk_render_node_unref(node) }
        bounds.origin.x *= Float(scale)
        bounds.origin.y *= Float(scale)
        var viewport = graphene_rect_t(
            origin: bounds.origin, size: graphene_size_t(width: Float(width), height: Float(height)))
        guard let texture = gsk_renderer_render_texture(renderer, node, &viewport) else { return nil }
        defer { g_object_unref(UnsafeMutableRawPointer(texture)) }

        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        gdk_texture_download(texture, &bytes, gsize(width * 4))
        return points.map { point in
            let (x, y) = (Int(point.0 * Double(scale)), Int(point.1 * Double(scale)))
            guard x >= 0, y >= 0, x < width, y < height else { return 0 }
            let at = (y * width + x) * 4
            return UInt32(bytes[at + 3]) << 24 | UInt32(bytes[at + 2]) << 16 | UInt32(bytes[at + 1]) << 8
                | UInt32(bytes[at])
        }
    }
}

/// Whether two ARGB colors differ by at most `tolerance` in each channel - GTK rounds an opacity to 256 steps.
func near(_ a: UInt32, _ b: UInt32, within tolerance: Int = 2) -> Bool {
    (0..<4).allSatisfy { shift in
        abs(Int((a >> (shift * 8)) & 0xFF) - Int((b >> (shift * 8)) & 0xFF)) <= tolerance
    }
}

extension GTKNavigationStackView {
    /// The title of the page GTK shows.
    var visiblePageTitle: String? {
        guard let navigation = gtk_widget_get_first_child(widget),
              let page = adw_navigation_view_get_visible_page(navigation.opaque),
              let title = adw_navigation_page_get_title(page)
        else { return nil }
        return String(cString: title)
    }
}

extension GTKSwitchView {
    /// Turns the switch as the user's click does.
    func toggle() {
        gtk_switch_set_active(control.opaque, isOn ? 0 : 1)
    }
}

extension GTKSliderView {
    /// Moves the thumb to `value` as the user's drag does.
    func move(to value: Double) {
        gtk_range_set_value(widget.of(GtkRange.self), value)
    }
}

extension GTKTextFieldView {
    /// Changes the field's words as the user's typing does: written outside a program's write.
    func type(_ text: String) {
        gtk_editable_set_text(widget.opaque, text)
    }
}

extension GTKButtonView {
    /// Clicks the button as the pointer's release does - its `clicked` signal - then lets GTK lay out what that
    /// changed.
    func click() {
        GTKTestHost.click(widget)
    }
}

extension GTKTestHost {
    /// The folder the tests keep their values in, aside from the user's.
    static let keptFolder = String(cString: g_get_tmp_dir()) + "/stateui-gtk-tests"

    /// Clicks a `GtkButton` as the pointer's release does, then lets GTK lay out what that changed.
    static func click(_ button: GTKWidget) {
        // A split button's click is its own signal: its main part's.
        let split = g_type_check_instance_is_a(button.of(GTypeInstance.self), adw_split_button_get_type()) != 0
        let type = split ? adw_split_button_get_type() : gtk_button_get_type()
        var instance = GValue()
        g_value_init(&instance, type)
        g_value_set_object(&instance, UnsafeMutableRawPointer(button))
        g_signal_emitv(&instance, g_signal_lookup("clicked", type), 0, nil)
        g_value_unset(&instance)
        pump(0.05)
    }

    /// The widgets directly under `widget`, in order.
    static func children(of widget: GTKWidget) -> [GTKWidget] {
        var found: [GTKWidget] = []
        var child = gtk_widget_get_first_child(widget)
        while let each = child {
            found.append(each)
            child = gtk_widget_get_next_sibling(each)
        }
        return found
    }

    /// Every widget under `widget`, itself first, in order.
    static func descendants(of widget: GTKWidget) -> [GTKWidget] {
        var found = [widget]
        var child = gtk_widget_get_first_child(widget)
        while let each = child {
            found += descendants(of: each)
            child = gtk_widget_get_next_sibling(each)
        }
        return found
    }

    /// The CSS classes `widget` wears.
    static func classes(of widget: GTKWidget) -> [String] {
        guard let names = gtk_widget_get_css_classes(widget) else { return [] }
        defer { g_strfreev(names) }
        var classes: [String] = []
        var index = 0
        while let name = names[index] {
            classes.append(String(cString: name))
            index += 1
        }
        return classes
    }

    /// Whether `widget` is of the class `type` names.
    static func holds(_ widget: GTKWidget, _ type: GType) -> Bool {
        g_type_check_instance_is_a(widget.of(GTypeInstance.self), type) != 0
    }
}
