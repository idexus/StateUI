// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// How a movement ended - what `MotionRun.result()` answers, once.
///
///     switch try await $fade.motionChannel?.move(to: 0).result() {
///     case .reached: remove()
///     case .superseded, .stopped, .detached, .notStarted, nil: break
///     }
///
/// Design: docs/design/core/channels.md#a-movements-result
public enum MotionResult: Equatable, Sendable {
    /// The value stands at the destination it was sent to: it traveled there,
    /// or was put there at once - under `.none`, with less motion asked for,
    /// or standing there already.
    case reached

    /// Something newer took the value over: another destination, a movement
    /// under `.none`, the user's hand, an engine taking the state over, or
    /// what views declare for the state coming to disagree.
    case superseded

    /// `stop()` ended it where it stood.
    case stopped

    /// Nothing carries the movement any more: the state's last receiver
    /// left, or the animator that had it left or was replaced.
    case detached

    /// No movement was made.
    case notStarted(MotionRefusal)
}

/// Why no movement was made.
public enum MotionRefusal: Equatable, Sendable {
    /// Nothing consumes the state any more: a channel kept past its last
    /// consumer writes nothing.
    case noConsumer

    /// The state refuses the destination; nothing is written.
    case invalidDestination

    /// An engine of the application animates the state, which takes no motion;
    /// nothing is written.
    case incompatibleAnimator

    /// The state is a conversion with no way back; nothing is written.
    case readOnlyConversion

    /// What views declare for the state disagrees - two laws given with
    /// `.motionLaw(_:for:)`, two animators, or an animator beside a law;
    /// nothing is written. A movement that does not animate, `.none`, goes
    /// through all the same.
    case conflictingDeclarations
}
