// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One view's drags, as GTK's own controllers: a drag source carrying the view's words as UTF-8 text, and a drop
/// target taking a string - and a list of files where the view takes files - each telling the host layer what it
/// heard (`HeardInput`) by the view's number. A private value is dragged the same way, its picture the
/// widget as it shows, carrying nothing another view takes: the surface's own target tells its way, as a press
/// dragged.
/// Design: docs/design/platforms/gtk/input.md#a-drag-between-views
@MainActor
final class GTKDragAndDrop {
    private let widget: GTKWidget
    private let number: Int64
    private var source: OpaquePointer?
    private var target: OpaquePointer?

    /// What a drag of the view carries and what it takes, as it stands.
    private(set) var offered = DragAndDropOffer.none

    /// Whether the view provides a value for its local drop surface.
    private(set) var carriesPart = false

    /// The kind a part's drag carries: nothing another view takes, the drag's own in this process.
    nonisolated static let partFormat = "application/x-stateui-local-value"

    /// The part whose drag is under way, its surface's target telling its way.
    private(set) static var carried: GTKDragAndDrop?

    /// Where the part was pressed, in the view and in its widget, then where its drag began and stands, in the window.
    private var from = Point.zero
    private var pressedInWidget = Point.zero
    private var start: Point?
    private var at = Point.zero

    /// What hears what the view heard of a drag.
    var heard: ((HeardInput) -> Void)?

    init(widget: GTKWidget, number: Int64) {
        self.widget = widget
        self.number = number
    }

    /// Puts on the view the controllers `offered` asks for, and takes away those it no longer does.
    func offer(_ offered: DragAndDropOffer, carriesPart: Bool = false) {
        let before = self.offered, turned = carriesPart != self.carriesPart
        if self.carriesPart && !carriesPart { partEnded(taken: false) }
        self.offered = offered
        self.carriesPart = carriesPart
        let drags = offered.words != nil || carriesPart
        if drags != (source != nil) || (drags && turned) {
            if let source {
                GTKControllers.takeOff(source, from: widget)
                self.source = nil
            }
            if drags { source = makeSource() }
        }
        guard offered.takesWords != before.takesWords || offered.takesFiles != before.takesFiles else { return }
        if let target {
            GTKControllers.takeOff(target, from: widget)
            self.target = nil
        }
        if offered.takesWords || offered.takesFiles { target = makeTarget(offered) }
    }

    func detach() {
        offer(.none)
    }

    /// The drag source: what it carries asked as it prepares, its start and its end told.
    private func makeSource() -> OpaquePointer {
        let source = gtk_drag_source_new()!
        gtk_drag_source_set_actions(source, carriesPart ? GDK_ACTION_MOVE : GDK_ACTION_COPY)
        let prepare: @convention(c) (UnsafeMutableRawPointer?, Double, Double, gpointer?) -> UnsafeMutablePointer<GdkContentProvider>? = {
            source, x, y, data in
            let sourceAddress = Int(bitPattern: source)
            let (part, words) = MainActor.assumeIsolated { () -> (Bool, String?) in
                guard let drags = GTKView.find(viewNumber(data))?.dragAndDrop else { return (false, nil) }
                if drags.carriesPart {
                    return (drags.preparePart(OpaquePointer(bitPattern: sourceAddress), at: Point(x: x, y: y)), nil)
                }
                return (false, drags.offered.words)
            }
            if part {
                let bytes = g_bytes_new(nil, 0)
                defer { g_bytes_unref(bytes) }
                return gdk_content_provider_new_for_bytes(GTKDragAndDrop.partFormat, bytes)
            }
            guard let words else { return nil }
            let bytes = Array(words.utf8).withUnsafeBytes { g_bytes_new($0.baseAddress, gsize($0.count)) }
            defer { g_bytes_unref(bytes) }
            return gdk_content_provider_new_for_bytes("text/plain;charset=utf-8", bytes)
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(source), "prepare", unsafeBitCast(prepare, to: GCallback.self),
            UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        connectSignal(UnsafeMutableRawPointer(source), "drag-begin", number: number) {
            (_: UnsafeMutableRawPointer?, _: UnsafeMutableRawPointer?, data) in
            MainActor.assumeIsolated {
                guard let drags = GTKView.find(viewNumber(data))?.dragAndDrop else { return }
                if drags.carriesPart { drags.partBegan() } else { drags.heard?(.dragStarted) }
            }
        }
        let ended: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, gpointer?) -> Void = {
            _, _, _, data in
            MainActor.assumeIsolated {
                guard let drags = GTKView.find(viewNumber(data))?.dragAndDrop else { return }
                // A part no target took - let go anywhere else, or taken away - is cancelled.
                if drags.carriesPart { drags.partEnded(taken: false) } else { drags.heard?(.dragEnded) }
            }
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(source), "drag-end", unsafeBitCast(ended, to: GCallback.self),
            UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        gtk_widget_add_controller(widget, source)
        return source
    }

    /// A part's drag prepared at `point` of its widget: the drag under way, its picture the widget as it shows, held
    /// where the press is.
    @discardableResult
    func preparePart(_ source: OpaquePointer?, at point: Point) -> Bool {
        // GTK also prepares enclosing drag sources after the deepest one began.
        if let deeper = Self.carried, deeper !== self, deeper.stands(in: widget) { return false }
        pressedInWidget = point
        let box = GTKView.boxOrigin(of: widget)
        from = Point(x: point.x - box.x, y: point.y - box.y)
        start = nil
        at = .zero
        Self.carried = self
        if let source, let picture = gtk_widget_paintable_new(widget) {
            gtk_drag_source_set_icon(source, picture, Int32(point.x), Int32(point.y))
            g_object_unref(UnsafeMutableRawPointer(picture))
        }
        return true
    }

    func partBegan() {
        at = inWindow(pressedInWidget, of: widget)
        start = at
        dragged(.began, x: 0, y: 0, from: from)
    }

    /// Whether `surface` owns the part, as the host layer says (`owner`): no surface around it, nor one of another
    /// scope - which so takes no part in the drag and says no place of it.
    func belongs(to surface: GTKWidget) -> Bool {
        owner() == surface
    }

    /// The widget of the surface the part belongs to, as the host layer says (`localDropTarget`); nil for none.
    var owner: () -> GTKWidget? = { nil }

    /// Whether the part's widget stands inside `other`'s.
    func stands(in other: GTKWidget) -> Bool {
        gtk_widget_is_ancestor(widget, other) != 0
    }

    /// The part's drag stands at `point` of `surface`'s widget, which may scroll under it: what it moved is counted in the window.
    /// Let go there, `dropped`, it only stands there: a move told now would propose anew what was never shown.
    func partMoved(to point: Point, over surface: GTKWidget, dropped: Bool = false) {
        guard let start else { return }
        at = inWindow(point, of: surface)
        if !dropped { dragged(.changed, x: at.x - start.x, y: at.y - start.y, from: from) }
    }

    /// The part's drag left its surface: it stands over no place it could land.
    func partLeft() {
        guard let start else { return }
        at = Point(x: start.x - 100_000, y: start.y - 100_000)
        dragged(.changed, x: at.x - start.x, y: at.y - start.y, from: from)
    }

    /// The part let go where it stands: taken by its surface, the drag ends there; anywhere else, or taken away,
    /// it is cancelled. Told once.
    func partEnded(taken: Bool) {
        guard Self.carried === self else { return }
        Self.carried = nil
        let start = start ?? at
        self.start = nil
        dragged(taken ? .ended : .cancelled, x: at.x - start.x, y: at.y - start.y, from: from)
    }

    /// A part's drag at `phase`, `x` across and `y` down from where it began, `from`, in the view's points.
    func dragged(_ phase: GesturePhase, x: Double, y: Double, from: Point) {
        heard?(.drag(phase, x: x, y: y, from: from))
    }

    /// `point` of a widget, in the window holding it.
    private func inWindow(_ point: Point, of widget: GTKWidget) -> Point {
        guard let root = gtk_widget_get_root(widget) else { return point }
        var mine = graphene_point_t(x: Float(point.x), y: Float(point.y)), theirs = graphene_point_t()
        guard gtk_widget_compute_point(widget, GTKWidget(root), &mine, &theirs) != 0 else { return point }
        return Point(x: Double(theirs.x), y: Double(theirs.y))
    }

    /// The drop target: a string where the view takes words, a list of files where it takes files.
    private func makeTarget(_ offered: DragAndDropOffer) -> OpaquePointer {
        let target = gtk_drop_target_new(0, GDK_ACTION_COPY)!
        var types: [GType] = []
        if offered.takesWords { types.append(g_type_from_name("gchararray")) }
        if offered.takesFiles { types.append(gdk_file_list_get_type()) }
        gtk_drop_target_set_gtypes(target, &types, gsize(types.count))
        let over: @convention(c) (UnsafeMutableRawPointer?, Double, Double, gpointer?) -> GdkDragAction = { _, _, _, data in
            MainActor.assumeIsolated { GTKView.find(viewNumber(data))?.dragAndDrop?.heard?(.dragOver) }
            return GDK_ACTION_COPY
        }
        for signal in ["enter", "motion"] {
            g_signal_connect_data(
                UnsafeMutableRawPointer(target), signal, unsafeBitCast(over, to: GCallback.self),
                UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        }
        connectSignal(UnsafeMutableRawPointer(target), "leave", number: number) { (_: UnsafeMutableRawPointer?, data) in
            MainActor.assumeIsolated { GTKView.find(viewNumber(data))?.dragAndDrop?.heard?(.dragLeft) }
        }
        let drop: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<GValue>?, Double, Double, gpointer?) -> gboolean = {
            _, value, _, _, data in
            guard let value, let heard = GTKDragAndDrop.heard(in: value) else { return 0 }
            MainActor.assumeIsolated { GTKView.find(viewNumber(data))?.dragAndDrop?.heard?(heard) }
            return 1
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(target), "drop", unsafeBitCast(drop, to: GCallback.self),
            UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        gtk_widget_add_controller(widget, target)
        return target
    }

    /// What a drop's value says: its words, or the files of a list - each by its path and name.
    nonisolated private static func heard(in value: UnsafePointer<GValue>) -> HeardInput? {
        if value.pointee.g_type == gdk_file_list_get_type() {
            guard let list = g_value_get_boxed(value) else { return nil }
            var files: [ChosenFile] = []
            var node = gdk_file_list_get_files(OpaquePointer(list))
            let first = node
            while let each = node {
                if let path = g_file_get_path(OpaquePointer(each.pointee.data)) {
                    let name = g_path_get_basename(path)
                    files.append(ChosenFile(address: String(cString: path), name: name.map { String(cString: $0) } ?? ""))
                    g_free(name)
                    g_free(path)
                }
                node = each.pointee.next
            }
            g_slist_free(first)
            return .filesDropped(files)
        }
        guard let words = g_value_get_string(value) else { return nil }
        return .textDropped(String(cString: words))
    }
}
