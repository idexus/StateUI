// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A movement `move(to:)` started: its one result, to be awaited apart from its start.
// Design: docs/design/core/journeys.md#a-movements-result

/// A movement as `move(to:)` answers it - started already, or refused; `result()`
/// waits for how it ends.
///
///     let fading = $fade.journey.move(to: 0)
///     if try await fading.result() == .reached(.animated) { … }
///
/// Every movement ends exactly once. A run nobody awaits ends all the same.
@MainActor
public final class MotionRun {
    /// How it ended, or nil while it is under way. Read at any time; a body
    /// reading it is not rebuilt when it changes.
    public var outcome: MotionResult? { awaited.outcome }

    /// The end, and who waits for it.
    private let awaited: Awaited<MotionResult>

    /// A movement under way, the host to answer its end.
    init() {
        awaited = Awaited()
        Self.open += 1
    }

    /// A movement that ended as it began: refused, or there already.
    init(ended result: MotionResult) {
        awaited = Awaited(ended: result)
    }

    /// How many movements are under way - what a test of leaks counts.
    static private(set) var open = 0

    /// Waits for the movement's end and answers how it ended. Once ended, it
    /// answers at once, as often as asked. A task cancelled while it waits
    /// stops waiting; the movement goes on for whoever else waits, and
    /// `stop()` is what ends it.
    ///
    /// - Throws: `CancellationError` where the waiting task is cancelled.
    @discardableResult
    public func result() async throws -> MotionResult {
        try await awaited.value()
    }

    /// Ends the movement with its one result; a second word is no word.
    func end(_ result: MotionResult) {
        if awaited.end(result) { Self.open -= 1 }
    }

    /// Ends it as a host's reply says: how the run ended, by its number. A reply no result answers to - a
    /// number nothing codes, or none - is no success: the movement ends detached, and it is said.
    /// Design: docs/design/core/journeys.md#a-movements-result
    func land(_ reply: Reply) {
        switch reply {
        case .finished(let values):
            guard let result = values.first?.number.flatMap(Self.result(coded:)) else {
                complain("A movement was answered by a word no result answers to (\(values)): it ends as "
                    + "detached, never as reached. A host answers a movement with `HostBoundary.complete`.")
                return end(.detached)
            }
            end(result)
        case .failed, .cancelled:
            // The host went, or the application's end took the waiter: nothing shows the state.
            end(.detached)
        }
    }

    /// The number an outcome crosses as: its place among every outcome a host can say - written out, so an outcome
    /// added is one the compiler asks for here, and `MotionRunTests` holds it to its place.
    static func code(of outcome: HostMotionOutcome) -> Double {
        switch outcome {
        case .animated: 0
        case .immediate(.alreadyAtDestination): 1
        case .immediate(.motionDisabled): 2
        case .immediate(.reducedMotion): 3
        case .superseded: 4
        case .stopped: 5
        case .detached: 6
        case .immediate(.noStartingValue): 7
        case .immediate(.notInterpolated): 8
        }
    }

    /// The result a number stands for, or nil for one nothing codes.
    private static func result(coded code: Double) -> MotionResult? {
        guard let place = Int(exactly: code), HostMotionOutcome.every.indices.contains(place) else { return nil }

        return HostMotionOutcome.every[place].result
    }
}
