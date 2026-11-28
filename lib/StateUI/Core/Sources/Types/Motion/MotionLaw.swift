// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// How a value animates when it changes: one vocabulary for the application, an
// element, a state and a single write.
// Design: docs/design/types/motion.md#one-vocabulary-in-four-places

/// How a value animates when it changes.
///
/// A change animates by default - assign a state and the control animates to
/// the new value - and a motion says how:
///
///     VStack { … }.motionLaw(.spring(response: .milliseconds(260)))
///
///     try $fade.motionChannel?.move(to: 0.1, .eased(.milliseconds(400)))
///
/// `.none` applies a change at once. `.eased`, `.spring` and `.glide` name a
/// timing law and its numbers. A state an engine of the application's animates
/// takes none: the engine mounted for it, `engine(animating:)`, moves it.
///
/// Design: docs/design/types/motion.md#three-laws
public struct MotionLaw: Equatable, Sendable {
    /// What a motion is, each kind with only its own numbers.
    /// Design: docs/design/types/motion.md#three-laws
    @_spi(Host) public enum Kind: Equatable, Sendable {
        /// Resolved where the change lands: the element's motion for a property it describes, the law declared for
        /// the binding for a state; else the application's, else `standard`.
        case inherited

        /// No animation.
        case none

        /// An engine of the application's animates the value.
        case custom

        /// A stated duration, in milliseconds, on a stated curve.
        case eased(milliseconds: UInt32, curve: Easing)

        /// A spring's response, in milliseconds, and its damping.
        case spring(milliseconds: UInt32, damping: Double)

        /// A glide setting out at the value's speed, in milliseconds the longest it takes.
        case glide(milliseconds: UInt32)
    }

    /// What this motion is.
    @_spi(Host) public let kind: Kind

    /// An eased motion's length, a spring's response or the longest a glide takes, in milliseconds; nought for a
    /// motion the host does not time.
    @_spi(Host) public var milliseconds: UInt32 {
        switch kind {
        case .eased(let milliseconds, _), .spring(let milliseconds, _), .glide(let milliseconds): milliseconds
        case .inherited, .none, .custom: 0
        }
    }

    /// Whether the host animates a change under this motion: an eased, a spring or a glide one - never `none`, an
    /// engine's own, or the inherited one before it is resolved.
    @_spi(Host) public var animates: Bool {
        switch kind {
        case .eased, .spring, .glide: true
        case .inherited, .none, .custom: false
        }
    }

    /// The motion a change takes where none is named, resolved where it lands:
    /// a property an element describes takes the element's own motion, else
    /// the application's, else `standard`; a state takes the law declared for
    /// its binding (`.motionLaw(_:for:)`), else the application's, else
    /// `standard` - never a receiver's own `.motionLaw(_:)`.
    ///
    /// A plain assignment and `move(to:)` naming no motion agree about it; the
    /// move answers a `MotionRun` whose `result()` waits, and starts only on a
    /// state something consumes (`.notStarted(.noConsumer)` else).
    public static let inherited = MotionLaw(kind: .inherited)

    /// No animation: the change is applied at once.
    public static let none = MotionLaw(kind: .none)

    /// The law of a state an engine of the application's animates, as its image
    /// carries it: the host animates nothing.
    /// Design: docs/design/types/motion.md#an-engine-animates-a-state-of-its-own
    @_spi(Host) public static let custom = MotionLaw(kind: .custom)

    /// An animation of a stated duration on a stated curve.
    ///
    ///     .motionLaw(.eased(.milliseconds(400)))
    ///
    /// It takes the stated time whatever the distance: right for something
    /// whose distance is known, such as a fade, a page sliding in, or a card
    /// turning over. One that takes no time is `none`.
    ///
    /// - Parameters:
    ///   - length: how long it takes, to the millisecond.
    ///   - curve: how it spends that time. `.cubicOut` arrives gently, which is
    ///     what almost everything on screen wants.
    /// - Returns: the motion.
    public static func eased(_ length: Duration, curve: Easing = .cubicOut) -> MotionLaw {
        let milliseconds = MotionLaw.milliseconds(of: length)

        return milliseconds == 0 ? .none : MotionLaw(kind: .eased(milliseconds: milliseconds, curve: curve))
    }

    /// A glide: the value sets out at the speed it has and slows onto its
    /// destination, as long as that speed takes to get there - what a value
    /// already moving goes on with.
    ///
    ///     try $offset.motionChannel?.move(to: 0, .glide(longest: .milliseconds(800)))
    ///
    /// It always lands where it is sent, never sooner than 80 milliseconds nor
    /// later than `longest`; a value standing still, or going the other way,
    /// takes half of `longest`. Where a throw alone would carry the value is
    /// `sample.reach(.glide(longest:))`.
    ///
    /// - Parameter longest: the longest it may take, to the millisecond.
    /// - Returns: the motion.
    /// Design: docs/design/types/motion.md#a-glide
    public static func glide(longest: Duration) -> MotionLaw {
        let milliseconds = MotionLaw.milliseconds(of: longest)

        return milliseconds == 0 ? .none : MotionLaw(kind: .glide(milliseconds: milliseconds))
    }

    /// A mass on a spring, which answers a change rather than timing it.
    ///
    ///     .motionLaw(.spring(response: .milliseconds(260)))
    ///
    /// It has no duration: a spring settles when it is done, and one whose
    /// destination changes mid-animation carries on from the speed it had.
    /// That makes it right for anything the user can interrupt - a card being
    /// dragged, a value still being chosen.
    ///
    /// - Parameters:
    ///   - response: how quickly it answers, to the millisecond and at least one. Smaller is snappier.
    ///   - damping: 1 comes to rest without overshooting; below 1 overshoots and oscillates, which is rarely what
    ///     a user expects. At least 0.05; a damping that is no number is 1.
    /// - Returns: the motion.
    public static func spring(response: Duration = .milliseconds(300), damping: Double = 1) -> MotionLaw {
        let spring = Spring(response: response, damping: damping)
        return MotionLaw(kind: .spring(milliseconds: spring.milliseconds, damping: spring.damping))
    }

    /// This motion, or `fallback` where this is the inherited one.
    func resolved(against fallback: MotionLaw) -> MotionLaw {
        kind == .inherited ? fallback : self
    }

    /// The default motion: 200 milliseconds on `.cubicOut`, for ordinary
    /// changes and a scroller's landing.
    public static let standard = MotionLaw.eased(.milliseconds(200))

    /// A length in whole milliseconds, nought for one before none, rounded to the nearest.
    static func milliseconds(of length: Duration) -> UInt32 {
        let (seconds, attoseconds) = length.components
        let whole = Double(seconds) * 1_000 + Double(attoseconds) / 1e15

        return UInt32(min(max(whole.rounded(), 0), Double(UInt32.max)))
    }
}
