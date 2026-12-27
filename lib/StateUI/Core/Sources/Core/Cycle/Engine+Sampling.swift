// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

/// One state an engine samples: what wakes the engine, the channel it is a consumer of, and the frame's word.
/// Design: docs/design/core/channels.md#an-engines-samples
@MainActor
struct SampledState<Value: ChannelValue> {
    /// What a changed sample moves: the state's presentation.
    let watch: any EngineWatch

    /// The state's channel, which the engine is a consumer of while its view stands.
    let consumed: ConsumedChannel
    private let lane: Int?
    var input: (ConsumedChannel, Int?) { (consumed, lane) }

    /// The host's last word of the channel; nil with none.
    private let said: () -> ChannelSample?

    /// Whether an engine wrote the state - this number of it - on the cycle under way: its sample of the frame
    /// is the host's answer, still to come.
    /// Design: docs/design/core/channels.md#an-engines-samples
    private let awaited: () -> Bool

    init(_ binding: Binding<Value>) {
        // A field that is an axis of its state travels on that state's channel: its lane of that sample.
        // Design: docs/design/core/state.md#a-field-that-is-an-axis
        if let axis = (binding as? Binding<Double>)?.ownedAxis(), let lane = axis.lane {
            let lanes = axis.owner.laneWatch(lane)
            watch = lanes
            self.lane = lane
            consumed = axis.consumed
            said = { lanes.sample }
            awaited = { [weak owner = axis.owner] in
                (owner?.shownChannel?.awaited ?? 0) & CarriedImage.bit(of: lane) != 0
            }
            return
        }

        lane = nil
        let storage = binding.storage
        watch = storage.presentation
        consumed = ConsumedChannel(of: binding)
        said = { storage.shownChannel?.sample }
        awaited = { (storage.shownChannel?.awaited ?? 0) != 0 }
    }

    /// The frame's sample, thrown for where the channel has said nothing yet - or has yet to answer what an
    /// engine wrote on this cycle: the engine runs in the round after the answer, handed one set of the frame.
    func taken(at time: Double) throws(Unsampled) -> MotionSample<Value> {
        guard let sample = said()?.motion(Value.self, at: time) else { throw .silent }
        guard !awaited() else { throw .awaited }

        return sample
    }
}

/// Why a state an engine samples has no sample of the frame: its channel has said nothing yet, or its answer to
/// a write of this cycle is still to come.
enum Unsampled: Error {
    case silent, awaited
}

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
    public func engine<First: ChannelValue, each More: ChannelValue>(
        sampling first: Binding<First>,
        _ more: repeat Binding<each More>,
        priority: Double = 0,
        _ run: @escaping @MainActor (EngineCycle, MotionSample<First>, repeat MotionSample<each More>) -> EngineAnswer
    ) -> Modified {
        // Every state is resolved once, as the view is described: what wakes the engine, what it consumes and
        // where its sample is read stand for the life of the declaration.
        let head = SampledState(first)
        let rest = (repeat SampledState(each more))
        var follows: [any EngineWatch] = [head.watch]
        var consumes = [head.consumed]
        for state in repeat each rest {
            follows.append(state.watch)
            consumes.append(state.consumed)
        }

        return engine(follows, consuming: consumes, priority: priority) { cycle in
            // The run's own instant for every sample of it; no run until each state has its word.
            let time = cycle.now
            do {
                return run(cycle, try head.taken(at: time), repeat try (each rest).taken(at: time))
            } catch Unsampled.awaited {
                // Awaiting an answer, the run is put off, not made: it keeps its clock and what it answered.
                Renderer.shared.board.putOffRun()
                return .wait
            } catch {
                return .wait
            }
        }
    }
}
