// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How a movement ended - what `MotionRun.result()` answers, once.
///
///     switch try await $fade.journey.move(to: 0).result() {
///     case .reached: remove()
///     case .superseded, .stopped, .detached, .notStarted: break
///     }
///
/// Design: docs/design/core/journeys.md#a-movements-result
public enum MotionResult: Equatable, Sendable {
    /// The value stands at the destination it was sent to.
    case reached(MotionArrival)

    /// Something newer took the value over: another destination, a snap, the
    /// user's hand.
    case superseded

    /// `stop()` ended it where it stood.
    case stopped

    /// Nothing shows the state any more: its last receiver left.
    case detached

    /// No movement was made.
    case notStarted(MotionRefusal)
}

/// How a movement reached its destination.
public enum MotionArrival: Equatable, Sendable {
    /// It traveled there.
    case animated

    /// It was put there at once.
    case immediate(MotionImmediateReason)
}

/// Why a movement was put at its destination at once.
public enum MotionImmediateReason: Equatable, Sendable {
    /// The value stood there already.
    case alreadyAtDestination

    /// Its motion does not animate - `.none`.
    case motionDisabled

    /// The user asks for less motion.
    case reducedMotion

    /// Nothing said where the value stood, so there was no beginning to
    /// travel from - a width left to the layout, sent to its first number.
    case noStartingValue

    /// Nothing leads from the value it stood at to the one it was sent to -
    /// a color sent to glass.
    case notInterpolated
}

/// Why no movement was made.
public enum MotionRefusal: Equatable, Sendable {
    /// Nothing shows the state. A channel kept past its last view writes
    /// nothing; a journey writes the destination, and nothing moves.
    case noReceiver

    /// The state refuses the destination; nothing is written.
    case invalidDestination

    /// The host carries the state as the value itself, which nothing animates.
    case unsupportedValue

    /// An engine of the application animates the state and none is registered.
    /// Through a channel nothing is written; a journey writes the destination,
    /// which is shown at once.
    case noAnimator

    /// An engine of the application animates the state, which takes no motion;
    /// nothing is written.
    case incompatibleAnimator

    /// Whoever asked no longer runs: its handler was superseded.
    case inactiveOwner

    /// The state is derived with no way back; nothing is written.
    case readOnlyDerived

    /// The view has no such property - its contract does not wear it, or the
    /// platform it stands on does not show it there; nothing is written.
    case unsupportedProperty

    /// Views declare different motions for the state with `.motion(_:for:)`;
    /// nothing is written. A movement that does not animate, `.none`, goes
    /// through all the same.
    case conflictingMotion
}
