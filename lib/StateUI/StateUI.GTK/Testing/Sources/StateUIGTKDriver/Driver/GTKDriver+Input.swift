// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@_spi(Host) import StateUIConformance

/// What a finger, a mouse and a trackpad do to a view, through the controllers it listens with: each act the
/// signals GTK's own controller emits as it recognizes it.
/// Design: docs/design/platforms/gtk/input.md#taps
extension GTKDriver {
    /// Performs `act` through `view`'s controllers; false where the view hears no such input.
    func input(_ act: DriverAction, on view: GTKView) -> Bool {
        if let button = view as? GTKButtonView, case .pressDown = act { pressButton(button, act) }
        if let button = view as? GTKButtonView, case .lift = act { pressButton(button, act) }
        if let button = view as? GTKButtonView, case .cancelPress = act { pressButton(button, act) }
        // A part its workspace carries: its drag and drop's way, told as the target tells it, step by step.
        if let part = view.dragAndDrop, part.carriesPart {
            switch act {
            case .pressDown(let point):
                pressed.at = point
                part.dragged(.began, x: 0, y: 0, from: point)
                return true
            case .drag(let point):
                part.dragged(.changed, x: point.x - pressed.at.x, y: point.y - pressed.at.y, from: pressed.at)
                return true
            case .lift(let point):
                part.dragged(.ended, x: point.x - pressed.at.x, y: point.y - pressed.at.y, from: pressed.at)
                return true
            case .cancelPress:
                part.dragged(.cancelled, x: 0, y: 0, from: pressed.at)
                return true
            default: break
            }
        }
        // A view that hears no hand - an axis of keyframes alone - holds no drag of the host's: a sweep reaches nothing.
        if case .sweep = act, !view.hearing.contains(.hand) { return true }
        guard let listening = view.listening else { return view is GTKButtonView && ["pressDown", "lift",
            "cancelPress"].contains(act.description) }
        let controllers = { (kind: Hearing) in listening.controllers[kind] ?? [] }
        // The press a tap is made of, or the one a view hears with no tap.
        let press = controllers(.taps).last ?? controllers(.presses).last
        runtime?.layOut()
        switch act {
        // Each tap a press - the press's drag gesture from its fall to its lift - and the click counting its run.
        case .tap, .activate:
            guard let click = controllers(.taps).first, let press = controllers(.taps).last else { return false }
            let (x, y) = Self.middle(of: view)
            for run in 1...Self.taps(in: act) {
                GTKTestHost.emit(press, "drag-begin", [x, y])
                GTKTestHost.emit(click, "pressed", [Double(run), x, y])
                GTKTestHost.emit(press, "drag-end", [0, 0])
                GTKTestHost.emit(click, "released", [Double(run), x, y])
            }
        // A long press: the click's press, the long press GTK recognizes, and the click's release.
        case .longPress:
            guard let hold = controllers(.longPresses).first else { return false }
            let (x, y) = Self.middle(of: view)
            let click = controllers(.taps).first
            if let click { GTKTestHost.emit(click, "pressed", [1, x, y]) }
            GTKTestHost.emit(hold, "pressed", [x, y])
            if let click { GTKTestHost.emit(click, "released", [1, x, y]) }
        case .pan(let offset):
            guard let drag = controllers(.drags).first else { return false }
            let (x, y) = Self.middle(of: view)
            GTKTestHost.emit(drag, "drag-begin", [x, y])
            GTKTestHost.emit(drag, "drag-update", [offset.x / 2, offset.y / 2])
            GTKTestHost.emit(drag, "drag-update", [offset.x, offset.y])
            GTKTestHost.emit(drag, "drag-end", [offset.x, offset.y])
        // A throw's speed is the events' times, which a signal emitted here carries none of: the hand reaches the
        // host's entry as the drag would hand it, with the speed - ✓.
        case .sweep(let offset, let velocity):
            listening.hand(.began, moved: .zero)
            listening.hand(.changed, moved: offset)
            listening.hand(.ended, moved: .zero, velocity: velocity)
        // A wheel's notches reach the host's entry as the scroll controller would hand them - ✓.
        case .notch(let notches):
            guard view.hearing.contains(.hand) else { return false }
            listening.notched(notches)
        // GTK takes no touch a driver could put down, so the fingers' place reaches the host's recognizer as GTK's
        // zoom would hand it - ✓.
        case .pinch(let scale, let at):
            guard view.hearing.contains(.pinches) else { return false }
            view.heard(.pinch(.began, scale: 1, at: at))
            view.heard(.pinch(.changed, scale: scale, at: at))
            view.heard(.pinch(.ended, scale: 1, at: at))
        case .rotate(let degrees, _):
            guard view.hearing.contains(.rotations) else { return false }
            listening.rotated(phase: .began, radians: 0)
            listening.rotated(phase: .changed, radians: degrees * .pi / 180)
            listening.rotated(phase: .ended, radians: 0)
        case .hover(let point):
            guard let motion = controllers(.pointer).first else { return false }
            GTKTestHost.emit(motion, "enter", [point.x, point.y])
            GTKTestHost.emit(motion, "motion", [point.x, point.y])
        case .leave:
            guard let motion = controllers(.pointer).first else { return false }
            GTKTestHost.emit(motion, "leave")
        // A press over a layout goes down, moves and lifts through the hand's own drag, as GTK emits it.
        case .pressDown(let point) where view.hearing.contains(.hand):
            guard let drag = controllers(.hand).first else { return false }
            pressed.at = point
            GTKTestHost.emit(drag, "drag-begin", [point.x, point.y])
        case .drag(let point) where view.hearing.contains(.hand):
            guard let drag = controllers(.hand).first else { return false }
            GTKTestHost.emit(drag, "drag-update", [point.x - pressed.at.x, point.y - pressed.at.y])
        case .lift(let point) where view.hearing.contains(.hand):
            guard let drag = controllers(.hand).first else { return false }
            GTKTestHost.emit(drag, "drag-end", [point.x - pressed.at.x, point.y - pressed.at.y])
        // GTK taking the press away: its gesture's own `cancel`, of the hand's drag or of each press.
        case .cancelPress where view.hearing.contains(.hand):
            guard let drag = controllers(.hand).first else { return false }
            GTKTestHost.emit(drag, "cancel")
        case .cancelPress:
            let presses = [controllers(.pointer).last, press].compactMap { $0 }
            guard !presses.isEmpty else { return view is GTKButtonView }
            for press in presses { GTKTestHost.emit(press, "cancel") }
        // A press goes down, moves and lifts through the pointer's own press, the press a tap is made of and the drag
        // of a view that also hears one, as GTK emits them to each gesture it holds.
        case .pressDown(let point):
            let presses = [controllers(.pointer).last, press, controllers(.drags).first].compactMap { $0 }
            guard !presses.isEmpty else { return view is GTKButtonView }
            pressed.at = point
            for press in presses { GTKTestHost.emit(press, "drag-begin", [point.x, point.y]) }
        case .drag(let point):
            let motion = controllers(.pointer).first, drag = controllers(.drags).first
            guard motion != nil || press != nil || drag != nil else { return false }
            if let motion { GTKTestHost.emit(motion, "motion", [point.x, point.y]) }
            for moved in [press, drag].compactMap({ $0 }) {
                GTKTestHost.emit(moved, "drag-update", [point.x - pressed.at.x, point.y - pressed.at.y])
            }
        case .lift(let point):
            let presses = [controllers(.pointer).last, press, controllers(.drags).first].compactMap { $0 }
            guard !presses.isEmpty else { return view is GTKButtonView }
            for press in presses { GTKTestHost.emit(press, "drag-end", [point.x - pressed.at.x, point.y - pressed.at.y]) }
        default: return false
        }
        return true
    }

    /// A press going down on a button or let go, as the button's own gesture takes it.
    private func pressButton(_ button: GTKButtonView, _ act: DriverAction) {
        if case .pressDown = act { GTKTestHost.emit(button.press, "drag-begin", [0, 0]) }
        if case .lift = act { GTKTestHost.emit(button.press, "drag-end", [0, 0]) }
        if case .cancelPress = act { GTKTestHost.emit(button.press, "cancel") }
    }

    /// How many taps an act is: a tap's count, one for activating a view that hears taps.
    private static func taps(in act: DriverAction) -> Int {
        if case .tap(let count) = act { return max(count, 1) }
        return 1
    }

    /// The middle of the view, where a tap lands.
    private static func middle(of view: GTKView) -> (Double, Double) {
        (Double(gtk_widget_get_width(view.widget)) / 2, Double(gtk_widget_get_height(view.widget)) / 2)
    }
}

/// Where the pointer's press went down, which its release is measured from.
final class GTKPress {
    var at = Point(x: 0, y: 0)
}
