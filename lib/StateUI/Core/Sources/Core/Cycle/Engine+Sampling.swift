// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One state an engine samples: what wakes the engine, the channel it is a consumer of, and the frame's word.
/// Design: docs/design/core/journeys.md#an-engines-samples
@MainActor
struct SampledState<Value: Walked> {
    /// What a changed sample moves: the state's presentation.
    let watch: any FollowedState

    /// The state's channel, which the engine is a consumer of while its view stands.
    let consumer: JourneyConsumer

    /// The host's last word of the channel; nil with none.
    private let said: () -> HostSample?

    init(_ binding: Binding<Value>) {
        // A field that is an axis of its state travels on that state's channel: its lane of that sample.
        // Design: docs/design/core/state.md#a-field-that-is-an-axis
        if let axis = (binding as? Binding<Double>)?.ownedAxis(), let lane = axis.lane {
            let lanes = axis.owner.laneWatch(lane)
            watch = lanes
            consumer = axis.consumer
            said = { lanes.sample }
            return
        }

        let storage = binding.storage
        watch = storage.presentation
        consumer = JourneyConsumer(of: Journey(of: binding))
        said = { storage.shownChannel?.sample }
    }

    /// The frame's sample, thrown for where the channel has said nothing yet.
    func taken(at time: Double) throws(Unsampled) -> MotionSample<Value> {
        guard let sample = said()?.motion(Value.self, at: time) else { throw Unsampled() }

        return sample
    }
}

/// A state an engine samples has no word of its channel yet.
struct Unsampled: Error {}

extension ModifiableElement {
    /// Arithmetic the host runs before it shows a frame, handed where each
    /// state stands on that frame.
    ///
    ///     Text(name)
    ///         .opacity($opacity)
    ///         .engine(sampling: $turn) { _, turn in
    ///             let next = min(max(1 - abs(turn.value - place), 0), 1)
    ///             if opacity != next { opacity = next }
    ///             return .wait
    ///         }
    ///
    /// The samples are the arguments, in the order the states are named, and
    /// all of one frame: with `$x` standing and `$y` moving, both carry that
    /// frame's time. The engine runs once every state named has a sample, and
    /// again when one changes - its value, the destination the host is taking
    /// it to, or its speed; time passing alone wakes it not, nor does what it
    /// writes itself. What it writes reaches the same frame: the layout and
    /// the views show it before the frame is shown. While its view stands the
    /// engine is a consumer of each state's channel, though no property shows
    /// the state.
    ///
    /// - Parameters:
    ///   - first: a state whose sample changing is a reason to run.
    ///   - more: any others.
    ///   - priority: where it comes in the order, ascending. 0 unless said.
    ///   - run: the arithmetic, handed the instant and each state's sample,
    ///     answering `.wait` until a sample changes or `.again` for the next frame.
    public func engine<First: Walked, each More: Walked>(
        sampling first: Binding<First>,
        _ more: repeat Binding<each More>,
        priority: Double = 0,
        _ run: @escaping @MainActor (EngineCycle, MotionSample<First>, repeat MotionSample<each More>) -> EngineAnswer
    ) -> Modified {
        // Every state is resolved once, as the view is described: what wakes the engine, what it consumes and
        // where its sample is read stand for the life of the declaration.
        let head = SampledState(first)
        let rest = (repeat SampledState(each more))
        var follows: [any FollowedState] = [head.watch]
        var consumes = [head.consumer]
        for state in repeat each rest {
            follows.append(state.watch)
            consumes.append(state.consumer)
        }

        return engine(follows, consuming: consumes, priority: priority) { cycle in
            // One frame's time for every sample of the run; no run until each state has its word.
            let time = Renderer.shared.board.frameTime
            do {
                return run(cycle, try head.taken(at: time), repeat try (each rest).taken(at: time))
            } catch {
                return .wait
            }
        }
    }
}
