// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

extension GTKView {
    /// What the surface answers a drag where it stands now: a move where a part of its own is carried over it, none
    /// where its proposal refuses the value or nothing of its own is carried.
    func localDropAction(carrying part: Bool) -> GdkDragAction {
        part && !refusesLocalValue ? GDK_ACTION_MOVE : GdkDragAction(rawValue: 0)
    }

    /// Installs the native target for this surface's private drag values.
    func takeLocalValues(_ take: Bool) {
        if let controller = localDropController {
            if !take {
                GTKControllers.takeOff(controller, from: widget)
                localDropController = nil
            }
            return
        }
        guard take else { return }
        let formats = GTKDragAndDrop.partFormat.withCString { name -> OpaquePointer? in
            var names: [UnsafePointer<CChar>?] = [name]
            return gdk_content_formats_new(&names, 1)
        }
        guard let target = gtk_drop_target_async_new(formats, GDK_ACTION_MOVE) else { return }
        let over: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Double, Double, gpointer?) -> GdkDragAction = {
            _, _, x, y, data in
            MainActor.assumeIsolated {
                let part = GTKView.localPart(over: viewNumber(data), at: Point(x: x, y: y)) != nil
                return GTKView.find(viewNumber(data))?.localDropAction(carrying: part) ?? GdkDragAction(rawValue: 0)
            }
        }
        for signal in ["drag-enter", "drag-motion"] {
            g_signal_connect_data(
                UnsafeMutableRawPointer(target), signal, unsafeBitCast(over, to: GCallback.self),
                UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        }
        let left: @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, gpointer?) -> Void = { _, _, data in
            MainActor.assumeIsolated {
                guard let surface = GTKView.find(viewNumber(data)) else { return }
                if let part = GTKDragAndDrop.carried, part.belongs(to: surface.widget) { part.partLeft() }
            }
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(target), "drag-leave", unsafeBitCast(left, to: GCallback.self),
            UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        let dropped: @convention(c) (UnsafeMutableRawPointer?, OpaquePointer?, Double, Double, gpointer?) -> gboolean = {
            _, drop, x, y, data in
            let taken = MainActor.assumeIsolated { () -> Bool in
                guard let part = GTKView.localPart(over: viewNumber(data), at: Point(x: x, y: y), dropped: true) else {
                    return false
                }
                part.partEnded(taken: true)
                return true
            }
            gdk_drop_finish(drop, taken ? GDK_ACTION_MOVE : GdkDragAction(rawValue: 0))
            return taken ? 1 : 0
        }
        g_signal_connect_data(
            UnsafeMutableRawPointer(target), "drop", unsafeBitCast(dropped, to: GCallback.self),
            UnsafeMutableRawPointer(bitPattern: Int(number)), nil, GConnectFlags(rawValue: 0))
        gtk_widget_add_controller(widget, target)
        localDropController = target
    }

    /// The part of the surface numbered `surface` dragged over it, told to stand at `point` of its widget - let go there where
    /// `dropped`; nil for none of its own.
    private static func localPart(over surface: Int64, at point: Point, dropped: Bool = false) -> GTKDragAndDrop? {
        guard let surface = GTKView.find(surface), let part = GTKDragAndDrop.carried, part.belongs(to: surface.widget)
        else { return nil }
        part.partMoved(to: point, over: surface.widget, dropped: dropped)
        return part
    }
}
