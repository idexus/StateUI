// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost

/// A press under way in a test's window: the view it went down on, and what it has become by the host layer's own
/// recognition - a drag past where it went down, the hand over a layout - with no distance to pass first.
/// Design: docs/design/host/testing.md#a-press-in-phases
@MainActor
struct ToolkitlessPress {
    weak var element: MountedElement?
    /// Where the press went down.
    let down: Point
    /// The value the view carries, held where the press went down, and what tells its drag began - told as the press moves.
    var value: (press: ValuePress, began: HeardInput)?
    /// Whether the press became the value's drag.
    var dragsValue = false
    var drag = DragRecognition(distance: .radius(0))
    var hand = HandRecognition(distance: .radius(0))
}

extension ToolkitlessDriver {
    /// A press went down on `element` at `point`: its pointer's press, a drag's and the hand's beginning, each where
    /// the view listens for it.
    func pressDown(at point: Point, on element: MountedElement, in runtime: HostRuntime) throws {
        guard press == nil else {
            throw DriverCannot("pressDown on \(element.type.name)", because: "a press is already under way")
        }
        let hearing = element.hearing
        guard !hearing.isDisjoint(with: [.taps, .pointer, .drags, .hand]) || element.handler(.clicked) != nil
            || element.carriesLocalValue || TestCollection.row(at: element) != nil else {
            throw DriverCannot("pressDown on \(element.type.name)", because: "it listens for no press")
        }
        var made = ToolkitlessPress(element: element, down: point)
        if element.carriesLocalValue { made.value = Self.valueHeld(at: point, on: element) }
        if hearing.contains(.pointer) { element.hear(.pointer(.pointerPressed, point), in: runtime) }
        if hearing.contains(.drags) { made.drag.pressed(at: point) }
        if hearing.contains(.hand), case .began(let at) = made.hand.down(0, at: point, inView: point) {
            element.hear(.hand(.began, moved: Point(x: 0, y: 0), velocity: nil, point: at), in: runtime)
        }
        press = made
    }

    /// The value `element` carries, held at `point` of it; nil where the element stands nowhere.
    private static func valueHeld(at point: Point, on element: MountedElement) -> (press: ValuePress, began: HeardInput)? {
        guard element.drawnFrame != nil else { return nil }
        var press = ValuePress()
        return press.heard(.pressDown(at: point), on: element).map { (press, $0) }
    }

    /// The press under way on `element` moved to `point`.
    func drag(to point: Point, on element: MountedElement, in runtime: HostRuntime) throws {
        guard var made = press, made.element === element else {
            throw DriverCannot("drag on \(element.type.name)", because: "no press went down on it")
        }
        if made.dragsValue || point != made.down && element.localDropTarget != nil {
            if !made.dragsValue, element.localDropTarget?.native.frameNumbers() == nil || element.native.frameNumbers() == nil {
                guard let surface = element.localDropTarget else { throw PressRefused("The drag surface left") }
                try endPress(at: nil, on: element, in: runtime)
                throw PressRefused("Dragging from \(Self.named(element)) to \(Self.named(surface)) requires frames. Supply a TestLayout.")
            }
            guard var value = made.value ?? Self.valueHeld(at: made.down, on: element) else { return }
            if !made.dragsValue {
                (made.value, made.dragsValue) = (value, true)
                // The press is the value's now: what else read it is taken away.
                let dragged = made.drag.ended(letGo: false), held = made.hand.up(0, letGo: false) == .ended(letGo: false)
                press = made
                if let dragged { element.hear(dragged, in: runtime) }
                if held { element.hear(.hand(.cancelled, moved: .zero, velocity: nil), in: runtime) }
                element.hear(value.began, in: runtime)
            }
            if let moved = value.press.heard(.drag(to: point), on: element) { element.hear(moved, in: runtime) }
            return
        }
        let hearing = element.hearing
        if hearing.contains(.pointer) { element.hear(.pointer(.pointerMoved, point), in: runtime) }
        if hearing.contains(.drags) {
            for input in made.drag.moved(to: point) { element.hear(input, in: runtime) }
        }
        if hearing.contains(.hand) {
            switch made.hand.moved(0, to: point) {
            case .asks(let travel):
                made.hand.answered(taken: element.hear(.hand(.changed, moved: travel, velocity: nil), in: runtime))
            case .moved(let step):
                element.hear(.hand(.changed, moved: step, velocity: nil), in: runtime)
            default:
                break
            }
        }
        press = made
    }

    /// The press under way on `element` let go at `point`, or - with none - taken away: a drag's and the hand's end,
    /// and for a press let go that never moved the view's tap or click.
    func endPress(at point: Point?, on element: MountedElement, in runtime: HostRuntime) throws {
        let letGo = point != nil
        guard var made = press, made.element === element else {
            throw DriverCannot("\(letGo ? "lift" : "cancelPress") on \(element.type.name)",
                               because: "no press went down on it")
        }
        press = nil
        if made.dragsValue, var value = made.value?.press {
            if let end = value.heard(point.map { .lift(at: $0) } ?? .cancelPress, on: element) { element.hear(end, in: runtime) }
            return
        }
        let hearing = element.hearing
        let moved = made.drag.isDragging || made.hand.isTaken
        if let ended = made.drag.ended(letGo: letGo) { element.hear(ended, in: runtime) }
        if case .ended = made.hand.up(0, letGo: letGo) {
            element.hear(.hand(letGo ? .ended : .cancelled, moved: Point(x: 0, y: 0), velocity: nil), in: runtime)
        }
        guard let point else { return }
        if hearing.contains(.pointer) { element.hear(.pointer(.pointerReleased, point), in: runtime) }
        guard !moved, element.acceptsContact else { return }
        if element.handler(.clicked) != nil {
            element.send(.clicked, [], in: runtime)
        } else if hearing.contains(.taps) {
            element.hear(.tap(run: 1), in: runtime)
        } else if point == made.down {
            _ = tapItem(at: element, count: 1)
        }
    }

    /// How a failure names `element`: its type and the identifier automation knows it by, where it has one.
    private static func named(_ element: MountedElement) -> String {
        let type = "the \(element.type.name)"
        return element.value(.accessibilityIdentifier)?.string.map { "\(type) \"\($0)\"" } ?? type
    }
}

/// A press the window ended as it refused a move of it: nothing is left to let go.
struct PressRefused: Error {
    let because: String

    init(_ because: String) {
        self.because = because
    }
}
