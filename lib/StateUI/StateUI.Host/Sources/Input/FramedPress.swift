// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// A view's own press as its effect is handed it: where it went down, how fast it goes, and what of it waits for
/// the next frame - a press told faster than the display draws is asked of once a frame.
/// Design: docs/design/host/interaction.md#a-views-own-press-and-drag
struct FramedPress: Sendable {
    /// Where the press went down, and where it last stood; nil while none stands.
    private var from: Point?
    private var last = Point.zero
    private var size = LayoutSize(width: 0, height: 0)

    private var trail = GestureVelocity()

    /// The press as it stood when it was last told, waiting for a frame.
    private(set) var waiting: PressUpdate?

    /// Whether a press stands on the view.
    var isDown: Bool { from != nil }

    /// A press at `phase` standing at `point` of a view `size` large, at `time`: what the effect is handed for it,
    /// kept for the next frame - nil for a step of a press that never went down.
    mutating func told(_ phase: GesturePhase, at point: Point, size: LayoutSize, time: Double) {
        if phase == .began {
            (from, last, trail) = (point, point, GestureVelocity())
        }
        guard let from else { return }

        self.size = size
        trail.moved(Point(x: point.x - last.x, y: point.y - last.y), at: time)
        last = point
        waiting = PressUpdate(
            phase: phase, location: point, displacement: Point(x: point.x - from.x, y: point.y - from.y),
            velocity: phase == .began ? .zero : trail.velocity(at: time),
            bounds: Rect(x: 0, y: 0, width: size.width, height: size.height))
        if phase == .ended || phase == .cancelled { self.from = nil }
    }

    /// The press taken away where it last stood, at `time` - by a hand that took the touch from the view: nothing
    /// for a view no press stands on.
    mutating func takenAway(time: Double) {
        guard from != nil else { return }
        told(.cancelled, at: last, size: size, time: time)
    }

    /// What waits, taken: the frame asks the effect of it once.
    mutating func taken() -> PressUpdate? {
        defer { waiting = nil }
        return waiting
    }
}
