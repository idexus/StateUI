// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// The hand over a custom layout, read alike on every host: a press dragged or a trackpad's fingers reported as they
/// move, a wheel's notches with no lift - ended after a pause on the frame clock - and the speed at the lift where
/// the platform tells none. What it answers the sessions say to the numbers the hand moves (`HandHolds.hand`).
/// Design: docs/design/host/runtime.md#the-hand-over-a-layout
@_spi(Host) public struct HandReading: Sendable {
    /// One report of the hand: its phase, how far it moved what is under it since the last, and how fast it goes,
    /// per second; a hand holding one view by itself, where it is and how long it has stood still.
    public struct Report: Equatable, Sendable {
        /// Where the gesture is: begun, moving, lifted or taken away.
        public let phase: GesturePhase

        /// How far the hand moved what is under it since the last report.
        public let moved: Point

        /// How fast the hand goes, per second - as it lifts, as fast as it lifted; nought as it begins.
        public let velocity: Point

        /// Whether the hand holds one view by itself rather than moving the run.
        public let holdsView: Bool

        /// Where a hand holding a view is, in points of the layout.
        public let at: Point

        /// How long a hand holding a view has stood still, in milliseconds.
        public let still: Double

        /// A report of `phase`.
        public init(
            _ phase: GesturePhase, moved: Point = .zero, velocity: Point = .zero, holdsView: Bool = false,
            at: Point = .zero, still: Double = 0
        ) {
            self.phase = phase
            self.moved = moved
            self.velocity = velocity
            self.holdsView = holdsView
            self.at = at
            self.still = still
        }

        /// The same report, of the hand holding a view at `at`.
        func holding(at: Point) -> Report {
            Report(phase, moved: moved, velocity: velocity, holdsView: true, at: at, still: still)
        }
    }

    /// How long a wheel stands still before it counts as let go, in milliseconds.
    public static let pause = 150.0

    /// How far back the speed at a lift is read, in milliseconds.
    public static let reading = 100.0

    /// The shortest time a speed is read over, in milliseconds: a display frame.
    public static let frame = 16.0

    /// How long a press stands still before it holds the view under it, in milliseconds: the long press the
    /// platforms share closely enough.
    public static let longPress = 500.0

    /// How many steps of a wheel, each slower than the last, say it was let go: a trackpad's momentum.
    public static let fade = 3

    /// How far back a wheel's pace is read, in milliseconds - four frames: steps come late, glued together or
    /// uneven, and their sum over a window says how fast the hand goes where one step alone does not.
    public static let window = 64.0

    /// The longest the momentum goes without a step, in milliseconds - six frames: a step after a longer gap is a
    /// hand that stopped it and moves again.
    public static let gap = 100.0

    /// How much faster than the momentum at its slowest the wheel must go to be a hand pushing again.
    public static let surge = 1.5

    /// The least a step moves, in points, to count toward a push or a fade: a slow hand and the momentum's tail
    /// creep a few points a frame, slowing and quickening by chance, and the system makes a momentum of none of it.
    public static let least = 8.0

    /// Whether a gesture is under way, and whether it is a wheel's.
    private var open = false
    public private(set) var isWheeling = false

    /// Whose the gesture the platform tells is: nil until its first move says. Kept after its lift, so what the
    /// platform tells after it - a trackpad's momentum - goes where the gesture went.
    public private(set) var claimed: Bool?

    /// Where a press went down and when, while nobody has it yet - and whether it may become a long press, as a
    /// trackpad's resting fingers may not - and how the view is taken by itself.
    private var press: (point: Point, time: Double, holds: Bool)?
    private var viewDrag: HostDrag?

    /// Whether the hand holds one view by itself, where it is, when it last moved on the frames' clock, and how many
    /// long presses it has stood still since, each told.
    public private(set) var holdsView = false
    private var viewAt = Point.zero
    private var viewMovedAt = 0.0
    private var stood = 0

    /// Whether a wheel holds the view - a trackpad's fingers the page tells as a wheel - and whether what still comes
    /// is the momentum after it let the view go, swallowed.
    private var wheelHolds = false
    private var wheelLetGo = false

    /// Whether the hand asks the frames for something: a wheel to let go, a press to hold a view, a held view
    /// standing still.
    public var wantsFrames: Bool {
        isWheeling || holdsView || (press?.holds == true && viewDrag?.begins == .longPress && claimed == nil)
    }

    /// How fast the hand goes, by its moves of the last `reading` milliseconds.
    private var trail = GestureVelocity()

    /// When the hand last moved.
    private var last = 0.0

    /// The part of a notch a fine wheel has turned toward the next, across and down.
    private var turned = Point.zero

    /// A wheel's steps of the last `window`, how fast they went - their sum over the window - which way, how many
    /// steps in a row went slower than the one before, and whether what still comes is the momentum after a lift,
    /// swallowed, with how fast it went at its slowest.
    private var steps: [(time: Double, size: Double)] = []
    private var pace = 0.0
    private var heading = Point.zero
    private var trough = 0.0
    private var fading = 0
    private var coasting = false

    /// A hand not begun.
    public init() {}

    /// Whether a layout moved `way` claims the hand whose first move is `moved`: along one axis, one more along
    /// it than across it; every way, any. A hand not yet moving is claimed by nobody.
    public static func claims(_ moved: Point, way: HandWay) -> Bool {
        guard way != .everyWay else { return moved != .zero }

        let along = abs(way == .horizontal ? moved.x : moved.y)
        let across = abs(way == .horizontal ? moved.y : moved.x)
        return along > 0 && along >= across
    }

    /// Whether a hand whose first move is `moved` is taken over a view whose values it moves `way` and which is
    /// taken by itself as `drag` says - the values' its way, the view's own as its drag begins - and any way where
    /// it already holds the view: what a toolkit asks before its drag begins.
    public static func takes(_ moved: Point, way: HandWay?, drag: HostDrag?, holding: Bool) -> Bool {
        holding || way.map { claims(moved, way: $0) } == true || drag.map { begins($0, with: moved) } == true
    }

    /// Whether a first move of `moved` takes a view by itself as `drag` says: at once any move, directional one
    /// its axis leads, a long press none - its frames do.
    public static func begins(_ drag: HostDrag, with moved: Point) -> Bool {
        switch drag.begins {
        case .immediately: moved != .zero
        case .directional:
            drag.orientations != .all
                && claims(moved, way: drag.orientations == .horizontal ? .horizontal : .vertical)
        case .longPress: false
        }
    }

    /// The hand at `phase` - a press dragged or a trackpad's fingers - moving what is under it by `moved` at `time`,
    /// lifting at `velocity` where the platform tells one, a press going down at `point` - or a trackpad's fingers
    /// resting where the pointer stands there (`onTrackpad`), which hold no long press: a view whose values go `way`
    /// takes a gesture whose first move goes that way; one taken by itself as `drag` says takes it as its drag
    /// begins - by its first move, or a press standing still `longPress` (`.longPress`, by the frames); the rest is left
    /// to whatever stands behind the view. A long press and a held view's standing are measured on the frames' clock,
    /// `now`; the hand's pace on the platform's, `time`. Whether it took this step, and what it says.
    /// Design: docs/design/host/runtime.md#the-hand-over-a-layout
    public mutating func hand(
        _ phase: GesturePhase, moved: Point, velocity: Point?, at time: Double, way: HandWay?,
        point: Point? = nil, onTrackpad: Bool = false, drag: HostDrag? = nil, now: Double? = nil
    ) -> (taken: Bool, reports: [Report]) {
        let now = now ?? time
        switch phase {
        case .began:
            claimed = nil
            holdsView = false
            viewDrag = drag
            press = point.map { ($0, now, !onTrackpad) }
            return (true, [])

        case .changed:
            if holdsView { return (true, viewDragged(moved, at: time, now: now)) }
            if claimed == nil {
                guard moved != .zero else { return (true, []) }

                claimed = way.map { Self.claims(moved, way: $0) } ?? false
                if claimed == true {
                    press = nil
                    return (true, began(at: time) + self.moved(moved, at: time))
                }
                guard let viewDrag, Self.begins(viewDrag, with: moved), let press else {
                    self.press = nil
                    return (false, [])
                }
                return (true, viewTaken(at: press.point, time: time, now: now) + viewDragged(moved, at: time, now: now))
            }
            guard claimed == true else { return (false, []) }

            return (true, self.moved(moved, at: time))

        case .ended, .cancelled:
            press = nil
            if holdsView {
                holdsView = false
                let at = viewAt
                return (true,
                    (phase == .ended ? lifted(at: time, velocity: velocity) : cancelled()).map { $0.holding(at: at) })
            }
            guard claimed == true else { return (false, []) }

            return (true, phase == .ended ? lifted(at: time, velocity: velocity) : cancelled())
        }
    }

    /// The press holds the view under `point` at `time`, `now` on the frames' clock: the hand is that view's to its
    /// lift.
    private mutating func viewTaken(at point: Point, time: Double, now: Double) -> [Report] {
        press = nil
        holdsView = true
        viewAt = point
        viewMovedAt = now
        stood = 0
        return began(at: time).map { $0.holding(at: point) }
    }

    /// The hand holding a view moved it by `moved` at `time`, `now` on the frames' clock.
    private mutating func viewDragged(_ moved: Point, at time: Double, now: Double) -> [Report] {
        viewAt = Point(x: viewAt.x + moved.x, y: viewAt.y + moved.y)
        viewMovedAt = now
        stood = 0
        return self.moved(moved, at: time).map { $0.holding(at: viewAt) }
    }

    /// A wheel's step moving what is under the hand by `moved` at `time`, over a layout moved `way`: taken where it
    /// moves its way - or, the pointer standing at `point` over a view taken by itself as `drag` says, where that drag
    /// begins with it: a trackpad's fingers the page tells as a wheel hold the view until the wheel stands still or
    /// its momentum fades, as a lift. Whether it was, and what it says.
    /// Design: docs/design/host/interaction.md#a-views-own-press-and-drag
    public mutating func wheel(
        _ moved: Point, at time: Double, way: HandWay?, point: Point? = nil, drag: HostDrag? = nil
    ) -> (taken: Bool, reports: [Report]) {
        if wheelHolds { return (true, heldByWheel(notched(moved, at: time), moved, at: time)) }
        if wheelLetGo {
            guard !notched(moved, at: time).isEmpty else {
                wheelLetGo = coasting
                return (true, [])
            }
            // What comes after the momentum is a wheel of its own, whose first step says whose it is.
            wheelLetGo = false
            isWheeling = false
            open = false
        }
        if let way, Self.claims(moved, way: way) { return (true, notched(moved, at: time)) }
        guard !isWheeling, !holdsView, let point, let drag, drag.begins != .longPress, Self.begins(drag, with: moved)
        else { return (false, []) }

        wheelHolds = true
        holdsView = true
        viewAt = point
        stood = 0
        return (true, heldByWheel(notched(moved, at: time), moved, at: time))
    }

    /// This reading as it coasts after its wheel let a view go - the momentum still to come, which no other view takes
    /// either; nil otherwise.
    public var momentumAfterAView: HandReading? { wheelLetGo && coasting ? self : nil }

    /// Whether a wheel's step of `moved` at `time` is the momentum after a lift, swallowed: no longer once a gap, a
    /// step against it or a push again ends it.
    public mutating func swallowsMomentum(_ moved: Point, at time: Double) -> Bool {
        guard coasting else { return false }
        guard notched(moved, at: time).isEmpty else {
            (coasting, isWheeling, open) = (false, false, false)
            return false
        }
        return true
    }

    /// What a wheel holding the view said, held at the view: each step moves it by `moved`, and the lift lets it go -
    /// the momentum after it swallowed.
    private mutating func heldByWheel(_ told: [Report], _ moved: Point, at time: Double) -> [Report] {
        told.map { report in
            switch report.phase {
            case .changed:
                viewAt = Point(x: viewAt.x + moved.x, y: viewAt.y + moved.y)
                viewMovedAt = time
                return report.holding(at: viewAt)
            case .ended, .cancelled:
                holdsView = false
                wheelHolds = false
                wheelLetGo = coasting
                return report.holding(at: viewAt)
            default:
                viewMovedAt = time
                return report.holding(at: viewAt)
            }
        }
    }

    /// A wheel's notches over a layout moved `way`, turned as `notches` says: taken where they turn its way, the
    /// whole notches they come to with what was turned before - a fine wheel's parts adding up, each way on its own
    /// - and none until they do.
    /// Design: docs/design/host/runtime.md#the-hand-over-a-layout
    public mutating func notches(_ notches: Point, way: HandWay?) -> (taken: Bool, steps: Point?) {
        guard let way, Self.claims(notches, way: way) else { return (false, nil) }

        turned = Point(
            x: turned.x + (way == .vertical ? 0 : notches.x), y: turned.y + (way == .horizontal ? 0 : notches.y))
        let whole = Point(x: turned.x.rounded(.towardZero), y: turned.y.rounded(.towardZero))
        turned = Point(x: turned.x - whole.x, y: turned.y - whole.y)
        guard whole != .zero else { return (true, nil) }

        return (true, whole)
    }

    /// The hand begins, at `time`: a wheel still open is let go first.
    public mutating func began(at time: Double) -> [Report] {
        let ended = isWheeling ? lifted(at: time, velocity: .zero) : []

        open = true
        coasting = false
        trail = GestureVelocity()
        last = time
        return ended + [Report(.began)]
    }

    /// The hand moved what is under it by `moved`, at `time`.
    public mutating func moved(_ moved: Point, at time: Double) -> [Report] {
        guard open else { return began(at: time) + self.moved(moved, at: time) }

        trail.moved(moved, at: time)
        last = time
        return [Report(.changed, moved: moved, velocity: trail.velocity(at: time))]
    }

    /// The hand lifted at `time`, as fast as the platform says, or as its last moves say where it says nothing.
    public mutating func lifted(at time: Double, velocity: Point?) -> [Report] {
        guard open else { return [] }

        let read = trail.velocity(at: time)

        open = false
        isWheeling = false
        trail = GestureVelocity()
        return [Report(.ended, velocity: velocity ?? read)]
    }

    /// The platform took the hand away.
    public mutating func cancelled() -> [Report] {
        guard open else { return [] }

        open = false
        isWheeling = false
        trail = GestureVelocity()
        return [Report(.cancelled)]
    }

    /// A wheel's notch moved what is under the hand by `moved`, at `time`: the first opens a gesture, and steps
    /// slowing `fade` times in a row let it go - what follows of the momentum is swallowed until a gap in it, a
    /// step against it, or one pushing again.
    /// Design: docs/design/host/runtime.md#the-hand-over-a-layout
    public mutating func notched(_ moved: Point, at time: Double) -> [Report] {
        let size = (moved.x * moved.x + moved.y * moved.y).squareRoot()
        steps = steps.filter { time - $0.time < Self.window } + [(time, size)]
        let before = pace
        pace = steps.reduce(0) { $0 + $1.size } / Self.window
        let against = moved.x * heading.x + moved.y * heading.y < 0
        if size > 0 { heading = moved }

        if coasting {
            trough = min(trough, pace)
            let pushed = pace > trough * Self.surge && size >= Self.least
            guard time - last > Self.gap || against || pushed else {
                last = time
                return []
            }
            coasting = false
        }
        guard isWheeling else {
            let begun = began(at: time)
            isWheeling = true
            fading = 0
            return begun + self.moved(moved, at: time)
        }

        if size >= Self.least { fading = pace < before ? fading + 1 : pace > before ? 0 : fading }
        guard fading >= Self.fade else { return self.moved(moved, at: time) }

        let lift = lifted(at: time, velocity: nil)
        coasting = true
        trough = pace
        last = time
        return lift
    }

    /// A frame at `time`: a wheel standing still for `pause` is let go, with no throw; a press standing still
    /// `longPress` holds the view under it, where the layout's views are taken so; a held view is told again each
    /// `longPress` it stands still.
    /// Design: docs/design/host/runtime.md#the-hand-over-a-layout
    public mutating func paced(at time: Double) -> [Report] {
        if let press, press.holds, claimed == nil, viewDrag?.begins == .longPress, time - press.time >= Self.longPress {
            return viewTaken(at: press.point, time: time, now: time)
        }
        if holdsView, time - viewMovedAt >= Double(stood + 1) * Self.longPress {
            stood += 1
            return [Report(.changed, holdsView: true, at: viewAt, still: time - viewMovedAt)]
        }
        guard isWheeling, time - last >= Self.pause else { return [] }

        let lift = lifted(at: time, velocity: .zero)
        guard wheelHolds else { return lift }

        holdsView = false
        wheelHolds = false
        return lift.map { $0.holding(at: viewAt) }
    }
}
