// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What an animation moves: a state's channel, a described property, a layout's place, or a sidebar's slide.
@_spi(Host) public enum AnimationTarget: Hashable, Comparable {
    /// One run of the channel of the state with this number: lanes one write sent on together.
    case state(Int32, run: Int)

    /// A property a patch described, on one mounted element.
    case described(DescribedMotionKey)

    /// The place a layout gave the mounted element with this key.
    case placed(UInt64)

    /// How far the sidebar of the sidebar view mounted with this key has slid in.
    case slide(UInt64)

    /// States first, then described properties, then places, then slides; each in key order.
    public static func < (left: Self, right: Self) -> Bool {
        switch (left, right) {
        case (.state(let a, let one), .state(let b, let other)): return (a, one) < (b, other)
        case (.described(let a), .described(let b)): return a < b
        case (.placed(let a), .placed(let b)): return a < b
        case (.slide(let a), .slide(let b)): return a < b
        default: return left.rank < right.rank
        }
    }

    private var rank: Int {
        switch self {
        case .state: return 0
        case .described: return 1
        case .placed: return 2
        case .slide: return 3
        }
    }
}

/// One running animation of a value, pure in the time handed to it.
/// Design: docs/design/host/motion.md#one-animator
@_spi(Host) public struct Animation: Equatable {
    /// Where each lane began.
    public let from: [Double]

    /// Where each lane is going.
    public let destination: [Double]

    /// Each lane's speed when it began, per second.
    public let velocity: [Double]

    /// The timing it runs under.
    public let law: MotionLaw

    /// When it began, in the frame clock's milliseconds.
    public let began: Double

    /// A animation from `from` to `destination`, begun at `began`.
    public init(from: [Double], destination: [Double], velocity: [Double], law: MotionLaw, began: Double) {
        self.from = from
        self.destination = destination
        self.velocity = velocity
        self.law = law
        self.began = began
    }

    /// At a transparent endpoint only opacity moves. Keep the visible RGB even across a retarget.
    /// Design: docs/design/host/motion.md#described-motion
    init(
        from: [Double], destination: [Double], velocity: [Double], law: MotionLaw, began: Double,
        colorsAt offsets: [Int]
    ) {
        var start = from, end = destination, speed = velocity
        for offset in offsets {
            let alpha = offset + 3
            let fadesIn = start[alpha] <= 0
            guard fadesIn != (end[alpha] <= 0) else { continue }
            for lane in offset..<alpha {
                if fadesIn { start[lane] = end[lane] }
                else { end[lane] = start[lane] }
                speed[lane] = 0
            }
        }
        self.init(from: start, destination: end, velocity: speed, law: law, began: began)
    }

    /// Each lane's value and speed at `now`, and whether it has arrived.
    public func position(at now: Double) -> (value: [Double], velocity: [Double], rested: Bool) {
        let sample = MotionLawArithmetic.sample(
            law, elapsed: max(0, now - began), from: from, destination: destination, velocity: velocity)
        return (sample.value, sample.velocity, sample.rested)
    }

    /// Whether it starts where it ends, standing still: nothing to animate.
    public var arrives: Bool {
        zip(from, destination).allSatisfy { abs($0 - $1) < MotionLawArithmetic.still }
            && velocity.allSatisfy { abs($0) < MotionLawArithmetic.stillSpeed }
    }
}

/// Where one animation stands after the animator advances.
@_spi(Host) public struct AnimationStep {
    /// What the animation moves.
    public let target: AnimationTarget

    /// Each lane's value.
    public let value: [Double]

    /// Each lane's speed, per second.
    public let velocity: [Double]

    /// Whether the animation arrived; an arrived animation has left the animator.
    public let rested: Bool
}

/// The runtime's one animator: every animation, advanced together in target order.
/// Design: docs/design/host/motion.md#one-animator
@_spi(Host) @MainActor public final class Animator {
    private var animations: [AnimationTarget: Animation] = [:]

    /// A animator with no animation under way.
    public init() {}

    /// Whether any animation is under way.
    public var isMoving: Bool { !animations.isEmpty }

    /// How many animations are under way.
    var entries: Int { animations.count }

    /// The animation under way for `target`.
    public func animation(for target: AnimationTarget) -> Animation? { animations[target] }

    /// Starts `animation` for `target`, in place of any animation it had.
    public func start(_ animation: Animation, for target: AnimationTarget) { animations[target] = animation }

    /// Ends `target`'s animation where it stands.
    public func halt(_ target: AnimationTarget) { animations[target] = nil }

    /// Advances every animation to `now` in target order; with less motion, each one arrives.
    public func advance(to now: Double, reducesMotion: Bool = false) -> [AnimationStep] {
        var steps: [AnimationStep] = []

        for target in animations.keys.sorted() {
            guard let animation = animations[target] else { continue }

            let position = reducesMotion
                ? (animation.destination, Array(repeating: 0, count: animation.destination.count), true)
                : animation.position(at: now)

            if position.2 { animations[target] = nil }
            steps.append(AnimationStep(target: target, value: position.0, velocity: position.1, rested: position.2))
        }

        return steps
    }

    /// Keeps only the animations whose target `keep` still has.
    public func retain(where keep: (AnimationTarget) -> Bool) {
        animations = animations.filter { keep($0.key) }
    }
}
