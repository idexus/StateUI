// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

extension ModifiableElement {
    /// Arithmetic the host runs on its own frames, whenever a state it follows has
    /// been written.
    ///
    ///     .engine(following: $scrolled) { _ in
    ///         backdrop = scrolled * 0.4      // the backdrop follows the scroll, slower
    ///     }
    ///
    /// `following:` names why it runs, not what it may touch: the arithmetic reads
    /// whatever the view captured, and wakes only when a followed state is written,
    /// by anyone. It runs on the cycle after such a write and once after every
    /// render that describes this view. It reads and writes states; it may not
    /// await, ask the host for anything, or touch a control, because it runs inside
    /// the frame the platform draws. Anything it remembers between cycles lives in
    /// a `@State`.
    ///
    /// Engines run in ascending `priority`, ties in the order first registered. Each
    /// is paired with its predecessor by the order the modifiers appear in, so one
    /// under an `if` makes every engine of the view start over.
    ///
    /// - Parameters:
    ///   - first: a state whose being written is a reason to run.
    ///   - more: any others.
    ///   - priority: where it comes in the order, ascending. 0 unless said.
    ///   - run: the arithmetic, handed the instant and how long it has been.
    public func engine<First, each More>(
        following first: Binding<First>,
        _ more: repeat Binding<each More>,
        priority: Double = 0,
        _ run: @escaping @MainActor (EngineCycle) -> Void
    ) -> Modified {
        var follows = [first.followed]
        var converting = [first.storage.conversion]
        for binding in repeat each more {
            follows.append(binding.followed)
            converting.append(binding.storage.conversion)
        }

        return engine(follows, converting: converting.compactMap { $0 }, priority: priority) { cycle in
            run(cycle)
            return .wait
        }
    }

    /// An engine that keeps tracking: it answers on each cycle whether it has more to
    /// do.
    ///
    ///     .engine(tracking: $running) { cycle in
    ///         guard running else { return .wait }
    ///
    ///         elapsed += cycle.elapsedSeconds
    ///         reading = "\(Int(elapsed)) s"
    ///         return .again
    ///     }
    ///
    /// `.again` holds the frame clock and runs next cycle; `.wait` lets it go until a
    /// tracked state is written - so `tracking:` may be left out, for a motion moved
    /// by time alone. Nothing bounds how long `.again` holds the clock. A sequence is
    /// a state the engine tracks and writes: a handler moving it wakes the engine,
    /// and the engine's own write wakes nothing.
    ///
    /// A `@State` the engine reads and does not track is recorded nowhere: writing
    /// it wakes nothing. Track it, or read it in the body and hand it over.
    ///
    /// - Parameters:
    ///   - tracking: the states whose being written is a reason to run. May be none.
    ///   - priority: where it comes in the order, ascending. 0 unless said.
    ///   - run: the arithmetic, answering whether to run again next cycle.
    public func engine<each Value>(
        tracking: repeat Binding<each Value>,
        priority: Double = 0,
        _ run: @escaping @MainActor (EngineCycle) -> EngineAnswer
    ) -> Modified {
        var follows: [any EngineWatch] = []
        var converting: [Conversion] = []
        for binding in repeat each tracking {
            follows.append(binding.followed)
            if let conversion = binding.storage.conversion { converting.append(conversion) }
        }

        return engine(follows, converting: converting, priority: priority, run)
    }

    /// Registers an engine woken by the writes of the states it `follows`, a consumer of the channels it `consumes`.
    func engine(
        _ follows: [any EngineWatch], consuming consumes: [ConsumedChannel] = [], converting: [Conversion] = [],
        priority: Double, _ run: @escaping @MainActor (EngineCycle) -> EngineAnswer
    ) -> Modified {
        modified {
            $0.engines.append(EngineDeclaration(
                follows: follows, consumes: consumes, converting: converting, priority: priority, run: run))
        }
    }
}
