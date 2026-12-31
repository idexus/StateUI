// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// A finger's and a pointer's acts, handed to the view's listening as its recognizers would hand them - a recognizer
/// the view does not listen with hears nothing, as UIKit sends it nothing - and to a control as its own tracking
/// of the touch sends its events.
/// Design: docs/design/platforms/uikit/conformance.md#what-the-driver-does
extension UIKitDriver {
    /// Runs `body` with the element's view and its listening, where it listens; the view must be one.
    func touch(_ element: MountedElement, _ body: (UIKitListening?, UIView) -> Void) throws {
        guard let native = element.native as? UIKitElement, let view = native.view else {
            throw DriverCannot("touch \(element.type.name), which shows no view")
        }
        runtime?.layOut()
        body(native.listening, view)
    }

    static func tap(_ listening: UIKitListening?, on view: UIView, count: Int) {
        guard let listening, listening.hearing.contains(.taps) else { return }
        for run in 1...max(1, count) {
            // The press, then UIKit's tap counting the run.
            let middle = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
            listening.press(.began, at: middle)
            listening.press(.ended, at: middle)
            let tap = DrivenTap(on: view)
            tap.point = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
            listening.tapRun = run
            listening.tapped(tap)
        }
    }

    /// A long press on the view's middle: UIKit's press recognizer begun.
    static func longPress(_ listening: UIKitListening?, on view: UIView) {
        guard let listening, listening.hearing.contains(.longPresses) else { return }
        let press = DrivenPress(on: view)
        press.point = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        listening.held(press)
    }

    /// A pan from the view's middle by `offset`, in two moves, let go where it ends.
    static func pan(_ listening: UIKitListening?, on view: UIView, by offset: Point) {
        guard let listening, listening.hearing.contains(.drags) else { return }
        let pan = DrivenPan(on: view)
        pan.start = CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        let window = view.window
        let start = view.convert(pan.start, to: window)
        let end = view.convert(CGPoint(x: pan.start.x + offset.x, y: pan.start.y + offset.y), to: window)
        for (state, share) in [(UIGestureRecognizer.State.began, 0.5), (.changed, 1.0), (.ended, 1.0)] {
            pan.driven = state
            // The finger travels in the window while the view beneath it can move.
            let point = CGPoint(x: start.x + (end.x - start.x) * share, y: start.y + (end.y - start.y) * share)
            pan.point = view.convert(point, from: window)
            listening.dragged(pan)
        }
    }

    /// A pinch at `share` of the view's size, spreading or closing to `scale`.
    static func pinch(_ listening: UIKitListening?, on view: UIView, by scale: Double, at share: Point) {
        guard let listening, listening.hearing.contains(.pinches) else { return }
        let pinch = DrivenPinch(on: view)
        pinch.point = CGPoint(x: view.bounds.width * share.x, y: view.bounds.height * share.y)
        for (state, scaled) in [(UIGestureRecognizer.State.began, 1.0), (.changed, scale), (.ended, scale)] {
            pinch.driven = state
            pinch.drivenScale = scaled
            listening.pinched(pinch)
        }
    }

    /// A rotation turning `degrees` clockwise.
    static func rotate(_ listening: UIKitListening?, on view: UIView, by degrees: Double) {
        guard let listening, listening.hearing.contains(.rotations) else { return }
        let rotation = DrivenRotation(on: view)
        for (state, turned) in [(UIGestureRecognizer.State.began, 0.0), (.changed, degrees), (.ended, degrees)] {
            rotation.driven = state
            rotation.drivenRotation = turned * .pi / 180
            listening.rotated(rotation)
        }
    }

    /// Whether a press reaches the view's own recognizer: it hears taps, or presses with no tap.
    private static func hearsPresses(_ listening: UIKitListening) -> Bool {
        !listening.hearing.isDisjoint(with: [.taps, .presses])
    }

    func pressDown(_ listening: UIKitListening?, on view: UIView, at point: Point) {
        (view as? UIControl)?.sendActions(for: .touchDown)
        let pan = DrivenPan(on: view)
        pan.start = CGPoint(x: point.x, y: point.y)
        pan.point = pan.start
        press = (pan, false)
        if let listening, Self.hearsPresses(listening) { listening.press(.began, at: pan.start) }
        if let listening, listening.hearing.contains(.hand) { listening.hand(.began, moved: .zero, point: point) }
        guard let listening, listening.hearing.contains(.pointer) else { return }
        let down = DrivenPress(on: view)
        down.point = pan.start
        listening.pressed(down)
    }

    func drag(_ listening: UIKitListening?, to point: Point) {
        guard let (pan, dragging) = press else { return }
        Self.track(pan.on, to: point)
        if let listening, Self.hearsPresses(listening) { listening.press(.changed, at: CGPoint(x: point.x, y: point.y)) }
        if let listening, listening.hearing.contains(.hand) {
            listening.hand(.changed, moved: Point(x: point.x - Double(pan.point.x), y: point.y - Double(pan.point.y)))
        }
        pan.point = CGPoint(x: point.x, y: point.y)
        pan.driven = dragging ? .changed : .began
        press = (pan, true)
        if let listening, listening.hearing.contains(.pointer) {
            let moved = DrivenPress(on: pan.on)
            (moved.point, moved.driven) = (pan.point, .changed)
            listening.pressed(moved)
        }
        guard let listening, listening.hearing.contains(.drags) else { return }
        listening.dragged(pan)
    }

    func lift(_ listening: UIKitListening?, at point: Point) {
        guard let (pan, dragging) = press else { return }
        press = nil
        // A slider's thumb stands under the finger as it lifts; UIKit says no other move then.
        if pan.on is UIKitSliderView { Self.track(pan.on, to: point) }
        (pan.on as? UIControl)?.sendActions(for: .touchUpInside)
        if let listening, listening.hearing.contains(.hand) { listening.hand(.ended, moved: .zero) }
        if let listening, Self.hearsPresses(listening) { listening.press(.ended, at: CGPoint(x: point.x, y: point.y)) }
        pan.point = CGPoint(x: point.x, y: point.y)
        if dragging, let listening, listening.hearing.contains(.drags) {
            pan.driven = .ended
            listening.dragged(pan)
        }
        guard let listening, listening.hearing.contains(.pointer) else { return }
        let up = DrivenPress(on: pan.on)
        up.driven = .ended
        up.point = pan.point
        listening.pressed(up)
    }

    /// The touch under way taken away, as UIKit cancels one: a control's cancel, and each recognizer's cancelled
    /// state told as its action tells it.
    func takeAway(_ listening: UIKitListening?) {
        guard let (pan, dragging) = press else { return }
        press = nil
        (pan.on as? UIControl)?.sendActions(for: .touchCancel)
        if let listening, listening.hearing.contains(.hand) { listening.hand(.cancelled, moved: .zero) }
        if let listening, Self.hearsPresses(listening) { listening.press(.cancelled, at: pan.point) }
        if dragging, let listening, listening.hearing.contains(.drags) {
            pan.driven = .cancelled
            listening.dragged(pan)
        }
        guard let listening, listening.hearing.contains(.pointer) else { return }
        let up = DrivenPress(on: pan.on)
        up.driven = .cancelled
        up.point = pan.point
        listening.pressed(up)
    }

    /// A control following a finger held on it, as its own tracking does: a slider's thumb under the finger.
    private static func track(_ view: UIView, to point: Point) {
        guard let slider = view as? UIKitSliderView, slider.bounds.width > 0 else {
            (view as? UIControl)?.sendActions(for: .touchDragInside)
            return
        }
        let share = min(max(point.x / slider.bounds.width, 0), 1)
        slider.value = slider.minimumValue + Float(share) * (slider.maximumValue - slider.minimumValue)
        slider.sendActions(for: .valueChanged)
    }

    static func hover(_ listening: UIKitListening?, on view: UIView, at point: Point) {
        guard let listening, listening.hearing.contains(.pointer) else { return }
        let hover = DrivenHover(on: view)
        hover.point = CGPoint(x: point.x, y: point.y)
        for state in [UIGestureRecognizer.State.began, .changed] {
            hover.driven = state
            listening.hovered(hover)
        }
    }

    static func leave(_ listening: UIKitListening?, on view: UIView) {
        guard let listening, listening.hearing.contains(.pointer) else { return }
        let hover = DrivenHover(on: view)
        hover.driven = .ended
        listening.hovered(hover)
    }
}
