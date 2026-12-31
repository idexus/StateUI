// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// One view's listening: a UIKit gesture recognizer for each kind of input the view listens for, what each heard
/// told in the contract's terms (`HeardInput`), a press dragged and a pinch read by the host layer's rules.
/// Design: docs/design/platforms/uikit/input.md
@MainActor
final class UIKitListening: NSObject, UIGestureRecognizerDelegate {
    private weak var view: UIView?

    /// What the view listens for.
    private(set) var hearing: Hearing = []

    /// What hears what the view heard, answering whether the element took it.
    var onHeard: ((HeardInput) -> Bool)?

    /// Which way the hand moves the layout the view is, where one does; whether the hand's first move begins over
    /// the view, by the host layer's rule.
    var handWay: (() -> HandWay?)?
    var takesHand: ((Point) -> Bool)?

    /// The view the hand's moves are measured in, which the hand itself does not move: the layout placing the
    /// view, else the view above it. A view the hand takes comes after it, and a move measured in the view itself
    /// would shrink as it came.
    /// Design: docs/design/platforms/uikit/input.md#the-hand-over-a-layout
    var handSpace: (() -> UIView?)?
    private var measured: UIView? { handSpace?() ?? view?.superview ?? view }

    /// The hand over a layout, and where it had come to at its last report; a wheel turned notch by notch over it,
    /// and where it had come to.
    private var handPan: UIKitHandPanRecognizer?
    private var handLast = CGPoint.zero
    private var handWheel: UIPanGestureRecognizer?
    private var wheelLast = CGPoint.zero

    private var recognizers: [Hearing: [UIGestureRecognizer]] = [:]

    /// The long press, while the view listens for one, and UIKit's own time, which a view saying none waits.
    private var hold: UILongPressGestureRecognizer?
    private var pointerPressByFinger = false
    private static let platformLongPress = UILongPressGestureRecognizer().minimumPressDuration

    /// The place in its quick run of the tap the tap recognizer follows, as the touch counts it.
    var tapRun = 1

    /// Whether the view counts a run of taps, which UIKit's tap recognizer counts; a single tap is the press's.
    var countsRuns = false

    /// The press dragged, by the host layer's rule, on the window; and the pinch's steps.
    private var drag = DragRecognition(distance: .eachAxis(x: 0, y: 0))
    private var pinch = PinchSteps()
    private var rotation = RotationSteps()

    init(view: UIView) {
        self.view = view
    }

    /// Listens for what `hearing` names: a kind newly asked for gets its recognizers, one no longer asked for loses
    /// them. A view that listens takes touches, as a label and a picture do not of themselves.
    func listen(for hearing: Hearing) {
        guard let view else { return }
        for kind in Hearing.kinds where hearing.contains(kind) != self.hearing.contains(kind) {
            if hearing.contains(kind) {
                let made = recognizers(for: kind)
                for recognizer in made {
                    recognizer.delegate = self
                    view.addGestureRecognizer(recognizer)
                }
                recognizers[kind] = made
            } else {
                for recognizer in recognizers[kind] ?? [] { view.removeGestureRecognizer(recognizer) }
                recognizers[kind] = nil
                if kind == .hand {
                    handPan = nil
                    handWheel = nil
                }
                if kind == .longPresses { hold = nil }
            }
        }
        self.hearing = hearing
    }

    private func recognizers(for kind: Hearing) -> [UIGestureRecognizer] {
        switch kind {
        case .taps:
            let press = UIKitPressRecognizer(target: nil, action: nil)
            press.onPress = { [weak self] phase, at, byFinger in self?.press(phase, at: at, byFinger: byFinger) }
            return [press, UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))]
        case .presses:
            // The view's own press, told as a tap's is, with no tap.
            let press = UIKitPressRecognizer(target: nil, action: nil)
            press.onPress = { [weak self] phase, at, byFinger in self?.press(phase, at: at, byFinger: byFinger) }
            return [press]
        case .longPresses:
            let press = UILongPressGestureRecognizer(target: self, action: #selector(held(_:)))
            hold = press
            return [press]
        case .pointer:
            let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
            press.minimumPressDuration = 0
            press.allowableMovement = .greatestFiniteMagnitude
            press.cancelsTouchesInView = false
            return [UIHoverGestureRecognizer(target: self, action: #selector(hovered(_:))), press]
        case .drags:
            let pan = UIPanGestureRecognizer(target: self, action: #selector(dragged(_:)))
            pan.maximumNumberOfTouches = 1
            return [pan]
        case .hand:
            // A finger and a trackpad's two fingers: one pan; a wheel turned notch by notch, which touches nothing:
            // another, each of its steps a notch.
            let pan = UIKitHandPanRecognizer(target: self, action: #selector(handMoved(_:)))
            pan.allowedScrollTypesMask = .continuous
            pan.onPress = { [weak self] at in self?.hand(.began, moved: .zero, point: at) }
            pan.onLift = { [weak self] cancelled in self?.hand(cancelled ? .cancelled : .ended, moved: .zero) }
            handPan = pan
            let wheel = UIPanGestureRecognizer(target: self, action: #selector(handNotched(_:)))
            wheel.allowedScrollTypesMask = .discrete
            wheel.allowedTouchTypes = []
            handWheel = wheel
            return [pan, wheel]
        case .rotations: return [UIRotationGestureRecognizer(target: self, action: #selector(rotated(_:)))]
        default: return [UIPinchGestureRecognizer(target: self, action: #selector(pinched(_:)))]
        }
    }

    private func tell(_ heard: HeardInput) {
        _ = onHeard?(heard)
    }

    // MARK: - Taps

    @objc func tapped(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended, countsRuns else { return }
        tell(.tap(run: tapRun))
    }

    /// A press on the view at `phase`, at `point` in it, as a button takes one by the host layer's rule.
    /// Design: docs/design/platforms/uikit/input.md#a-press-as-a-button-takes-it
    func press(_ phase: GesturePhase, at point: CGPoint, byFinger: Bool = true) {
        guard let view else { return }
        let size = Size(width: Double(view.bounds.width), height: Double(view.bounds.height))
        tell(.press(phase, at: Point(x: Double(point.x), y: Double(point.y)), size: size, byFinger: byFinger))
    }

    // MARK: - A long press

    /// Waits `milliseconds` for a long press, or UIKit's own time for nil.
    /// Design: docs/design/platforms/uikit/input.md#a-long-press
    func wait(_ milliseconds: Double?) {
        hold?.minimumPressDuration = milliseconds.map { $0 / 1000 } ?? Self.platformLongPress
    }

    /// How long the view's long press waits, in milliseconds; nil while it listens for none.
    var longPressTime: Double? {
        hold.map { $0.minimumPressDuration * 1000 }
    }

    @objc func held(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began else { return }
        tell(.longPress)
    }

    // MARK: - The pointer

    @objc func hovered(_ recognizer: UIHoverGestureRecognizer) {
        let point = location(of: recognizer)
        switch recognizer.state {
        case .began: tell(.pointer(.pointerEntered, point))
        case .changed: tell(.pointer(.pointerMoved, point))
        case .ended, .cancelled, .failed: tell(.pointer(.pointerExited, Point(x: 0, y: 0)))
        default: break
        }
    }

    @objc func pressed(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began: tell(.pointer(.pointerPressed, location(of: recognizer), byFinger: pointerPressByFinger))
        case .changed: tell(.pointer(.pointerMoved, location(of: recognizer), byFinger: pointerPressByFinger))
        case .ended, .cancelled: tell(.pointer(.pointerReleased, location(of: recognizer), byFinger: pointerPressByFinger))
        default: break
        }
    }

    // MARK: - A press dragged

    /// A pan UIKit recognized past its own distance: its press put back where it went down, on the window, which
    /// the view it moves does not move.
    /// Design: docs/design/platforms/uikit/input.md#a-press-dragged
    @objc func dragged(_ recognizer: UIPanGestureRecognizer) {
        let window = view?.window
        let now = recognizer.location(in: window)
        switch recognizer.state {
        case .began:
            let moved = recognizer.translation(in: window)
            let (here, came) = (recognizer.location(in: view), recognizer.translation(in: view))
            drag = DragRecognition(distance: .eachAxis(x: 0, y: 0))
            drag.pressed(
                at: Point(x: now.x - moved.x, y: now.y - moved.y), inView: Point(x: here.x - came.x, y: here.y - came.y))
            drag.moved(to: Point(x: now.x, y: now.y)).forEach(tell)
        case .changed:
            drag.moved(to: Point(x: now.x, y: now.y)).forEach(tell)
        case .ended:
            if let end = drag.ended(letGo: true) { tell(end) }
        case .cancelled, .failed:
            if let end = drag.ended(letGo: false) { tell(end) }
        default: break
        }
    }

    // MARK: - The hand over a layout

    /// The hand over a layout: what it moved since the last report, from the top left, and as it lifts, its speed.
    /// Design: docs/design/platforms/uikit/input.md#the-hand-over-a-layout
    @objc func handMoved(_ recognizer: UIPanGestureRecognizer) {
        let total = recognizer.translation(in: measured)
        switch recognizer.state {
        case .began:
            // A finger told its press as it went down; a trackpad's fingers touch nothing, and begin here.
            if handPan?.pressing != true { hand(.began, moved: .zero) }
            handPan?.dragging = true
            hand(.changed, moved: Point(x: total.x, y: total.y))
            handLast = total
        case .changed:
            hand(.changed, moved: Point(x: total.x - handLast.x, y: total.y - handLast.y))
            handLast = total
        case .ended:
            let velocity = recognizer.velocity(in: measured)
            hand(.ended, moved: .zero, velocity: Point(x: velocity.x, y: velocity.y))
        case .cancelled, .failed:
            hand(.cancelled, moved: .zero)
        default: break
        }
    }

    /// A wheel turned notch by notch over a layout: each step of it a notch, the way it moved what is under it.
    @objc func handNotched(_ recognizer: UIPanGestureRecognizer) {
        let total = recognizer.translation(in: view)
        if recognizer.state == .began { wheelLast = .zero }
        guard recognizer.state == .began || recognizer.state == .changed else { return }

        let step = CGPoint(x: total.x - wheelLast.x, y: total.y - wheelLast.y)
        wheelLast = total
        func notch(_ value: CGFloat) -> Double { value > 0 ? 1 : value < 0 ? -1 : 0 }
        if step != .zero { notched(Point(x: notch(step.x), y: notch(step.y))) }
    }

    /// A wheel's notches over a layout, as many as it turned, across and down: the host's entry. Whether the layout
    /// took them.
    @discardableResult
    func notched(_ notches: Point) -> Bool {
        onHeard?(.notch(notches)) ?? false
    }

    /// The hand at `phase`, having moved what is under it by `moved`, lifting at `velocity`: the host's entry. Whether
    /// the layout took it.
    @discardableResult
    func hand(_ phase: GesturePhase, moved: Point, velocity: Point? = nil, point: Point? = nil) -> Bool {
        onHeard?(.hand(phase, moved: moved, velocity: velocity, point: point)) ?? false
    }

    /// The hand over a layout begins only where the host layer's rule takes its first move or, from a trackpad or a
    /// wheel that tells none yet, its speed: along the layout's axis, across it where its views are taken so, any way
    /// where it holds one.
    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard recognizer === handPan || recognizer === handWheel, let pan = recognizer as? UIPanGestureRecognizer
        else { return true }

        let moved = pan.translation(in: measured)
        let first = moved == .zero ? pan.velocity(in: measured) : moved
        guard recognizer === handPan else {
            return HandReading.takes(Point(x: first.x, y: first.y), way: handWay?(), drag: nil, holding: false)
        }
        return handBegins(first: Point(x: first.x, y: first.y))
    }

    /// Whether the hand over a layout begins with its first move `first`, by the host layer's rule. A move it
    /// declines is told all the same: the pan tells nothing of the press after it, which would stand still for the
    /// host layer and hold a view.
    func handBegins(first: Point) -> Bool {
        let begins = takesHand?(first) ?? false
        if !begins { hand(.changed, moved: first) }
        return begins
    }

    // MARK: - A pinch

    /// A pinch's step: its scale since the last, and where, as shares of the view's size.
    @objc func pinched(_ recognizer: UIPinchGestureRecognizer) {
        let phase: GesturePhase
        switch recognizer.state {
        case .began: phase = .began
        case .changed: phase = .changed
        case .ended: phase = .ended
        // Taken away - another gesture won, or the system took the touches - it ends cancelled, as a drag does.
        case .cancelled, .failed: phase = .cancelled
        default: return
        }
        let step = pinch.step(phase, scale: phase == .changed ? recognizer.scale : 1)
        let size = view?.bounds.size ?? .zero
        let at = PinchSteps.share(of: location(of: recognizer), width: size.width, height: size.height)
        tell(.pinch(phase, scale: step, at: at))
    }

    /// A rotation's step: the degrees clockwise since the last.
    @objc func rotated(_ recognizer: UIRotationGestureRecognizer) {
        let phase: GesturePhase
        switch recognizer.state {
        case .began: phase = .began
        case .changed: phase = .changed
        case .ended: phase = .ended
        case .cancelled, .failed: phase = .cancelled
        default: return
        }
        tell(.rotation(phase, degrees: rotation.step(phase, degrees: Double(recognizer.rotation) * 180 / .pi)))
    }

    // MARK: - Recognizers together

    func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if recognizer.state == .possible, recognizer is UILongPressGestureRecognizer,
           recognizers[.pointer]?.contains(where: { $0 === recognizer }) == true {
            pointerPressByFinger = touch.type == .direct
        }
        if recognizer is UITapGestureRecognizer { tapRun = max(1, touch.tapCount) }
        if recognizer is UIKitPressRecognizer { return pressIsOwn(touch.view) }
        return true
    }

    /// Whether a touch on `touched` is a press of the view: one begun on a control inside - a button, a field - or
    /// on a view hearing its own taps is that one's, as UIKit keeps a control's touch from the gestures around it;
    /// one on the parts of a view that is a control is its own.
    private func pressIsOwn(_ touched: UIView?) -> Bool {
        guard let view, !(view is UIControl) else { return true }
        var each = touched
        while let inner = each, inner !== view {
            if inner is UIControl || inner.gestureRecognizers?.contains(where: { $0 is UIKitPressRecognizer }) == true {
                return false
            }
            each = inner.superview
        }
        return true
    }

    /// Every recognizer hears with the others but a stack's swipe back from within its page, which a drag comes
    /// before, and a long press, which keeps the view's tap and drag from the press.
    /// Design: docs/design/platforms/uikit/input.md#a-press-dragged
    /// Design: docs/design/platforms/uikit/input.md#a-long-press
    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        if dividerDrag(recognizer, precedes: other) { return false }
        // A scroll takes the press: its pan recognized, the press fails and is told taken away.
        if recognizer is UIKitPressRecognizer || other is UIKitPressRecognizer {
            let another = recognizer is UIKitPressRecognizer ? other : recognizer
            if let scroller = another.view as? UIScrollView, another === scroller.panGestureRecognizer { return false }
            return !isSwipeBack(another)
        }
        // The hand over a layout is the layout's alone: a scroller holding it does not move with it.
        if recognizer === handPan || recognizer === handWheel, other is UIPanGestureRecognizer { return false }
        // A long press is no tap of the view, and no drag of it.
        if let hold, recognizer === hold || other === hold, heldApart(recognizer === hold ? other : recognizer) {
            return false
        }
        return !isSwipeBack(other)
    }

    /// A scroller holding a layout waits for the layout's hand to fail - as it does for a gesture across its axis.
    func gestureRecognizer(
        _ recognizer: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        if dividerDrag(recognizer, precedes: other) { return true }
        if recognizer === handPan || recognizer === handWheel, let scroller = other.view as? UIScrollView,
           other === scroller.panGestureRecognizer {
            return true
        }
        return recognizer is UIPanGestureRecognizer && isSwipeBack(other)
    }

    private func dividerDrag(_ recognizer: UIGestureRecognizer, precedes other: UIGestureRecognizer) -> Bool {
        guard let divider = view as? UIKitSplitDivider, recognizer === recognizers[.drags]?.first,
              let scroller = other.view as? UIScrollView, other === scroller.panGestureRecognizer else { return false }
        return divider.isDescendant(of: scroller)
    }

    /// Whether `other` is the view's own tap or drag, which a long press keeps from it.
    private func heldApart(_ other: UIGestureRecognizer) -> Bool {
        [Hearing.taps, .drags].contains { kind in recognizers[kind]?.contains { $0 === other } == true }
    }

    /// Whether `other` is the swipe back from within the page of the stack the view stands in.
    private func isSwipeBack(_ other: UIGestureRecognizer) -> Bool {
        var responder: UIResponder? = view
        while let each = responder {
            if let stack = each as? UINavigationController { return other === stack.interactiveContentPopGestureRecognizer }
            responder = each.next
        }
        return false
    }

    /// Where the recognizer's touch is, in points of the view.
    private func location(of recognizer: UIGestureRecognizer) -> Point {
        let point = recognizer.location(in: view)
        return Point(x: point.x, y: point.y)
    }

    /// Lets go of every recognizer, as the element leaves.
    func detach() {
        listen(for: [])
        onHeard = nil
    }
}
#endif
