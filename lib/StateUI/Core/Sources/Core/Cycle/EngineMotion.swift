// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// An engine that animates a state: the one `engine(animating:)` mounted for it, while it stands.
// Design: docs/design/core/channels.md#an-engine-that-animates

/// What an engine animating a state reads and writes on one of its frames -
/// handed to the closure of `engine(animating:)`, and good for that call alone.
///
///     .engine(animating: $ball) { cycle, motion in
///         let seconds = cycle.elapsedSeconds
///         let pull = (motion.destination - motion.value) * 180 - motion.velocity * 24
///         let velocity = motion.velocity + pull * seconds
///         let value = motion.value + velocity * seconds
///         guard abs(motion.destination - value) > 0.5 || abs(velocity) > 1 else {
///             motion.finish()
///             return .wait
///         }
///         motion.update(value: value, velocity: velocity)
///         return .again
///     }
///
/// Kept past its call it writes nothing: a later frame has a token of its own.
@MainActor
public struct EngineMotion<Value: ChannelValue> {
    let storage: State<Value>.Storage

    /// The call it is good for.
    let token: Int

    /// Where the engine last put the value.
    public var value: Value { storage.channelLanes?.value ?? storage.value }

    /// Where the value is to go: the state's own value.
    public var destination: Value { storage.channelLanes?.destination ?? storage.value }

    /// The speed the engine last gave it: signed amounts a second, as the value's type says a speed.
    public var velocity: Value.Velocity {
        Value.velocity(lanes: storage.channelLanes?.velocity ?? ChannelLanes<Value>.still)
    }

    /// Puts the value where this frame shows it, at the speed it now has. It
    /// writes no destination. The host shows it on this frame, and whoever
    /// follows the channel reads it as the frame's sample.
    ///
    /// A speed that is not one finite number for each lane of the value is
    /// refused and said, and the frame writes nothing.
    ///
    /// - Parameters:
    ///   - value: where the value stands on this frame.
    ///   - velocity: how fast it goes: signed amounts a second.
    public func update(value: Value, velocity: Value.Velocity) {
        guard let animating = storage.animatingEngine, animating.admits(token), var lanes = storage.channelLanes else {
            if storage.animatingEngine?.finished == token {
                complain("An engine moved a value it had finished in the same frame: nothing is written. Return "
                    + "`.again` without `finish()` to go on.")
            }
            return
        }

        let speed = Value.velocityLanes(velocity)
        guard speed.count == Value.lanes else {
            return complain(
                "An engine gave a speed of \(speed.count) numbers to a value of \(Value.lanes) lanes. Nothing is written.")
        }
        guard speed.allSatisfy(\.isFinite) else {
            return complain("An engine gave a speed that is no number. Nothing is written.")
        }
        guard case .lanes(let stands) = value.carried(in: .current), stands.allSatisfy(\.isFinite) else {
            return complain("An engine gave a value that is no number. Nothing is written.")
        }

        lanes.value = value
        lanes.velocity = speed
        storage.lay([.value, .velocity], of: lanes)
        storage.offerSample(of: lanes)
    }

    /// Ends the movement: the value stands at its destination, still, and
    /// whoever awaits a `move` of it hears `.reached` once the host has
    /// shown that frame.
    public func finish() {
        guard let animating = storage.animatingEngine, animating.admits(token), var lanes = storage.channelLanes else { return }

        lanes.value = lanes.destination
        lanes.velocity = ChannelLanes<Value>.still
        storage.lay([.value, .velocity], of: lanes)
        storage.offerSample(of: lanes)
        animating.end(.reached, afterPresentation: true)
        animating.ended = .reached
        animating.finish(token)
    }
}

/// What a state keeps of the engine that animates it: which engine the declarations settled on, the call under way,
/// and the movements handed to it that await their end.
/// Design: docs/design/core/channels.md#an-engine-that-animates
@MainActor
final class AnimatingEngine {
    /// The engine that animates the state, by the number it is armed under; nil while none does.
    private(set) var engine: Int?

    /// What the state does as its animator changes, typed where the animating engine is made.
    private let changed: @MainActor (Int?) -> Void

    /// The call under way, or nil between calls: a token of another call writes nothing.
    private var live: Int?

    /// How many calls were made.
    private var calls = 0

    /// The waiters of the movements handed to the engine, by the ids they were booked under.
    private var runs: [Int] = []

    /// The waiters answered with the next frame the host shows: a newer destination before it supersedes them.
    private var presenting: [Int] = []

    /// The call whose movement finished: nothing more of it is written.
    private(set) var finished: Int?

    /// How many destinations the engine was handed, and how the movement to the last one ended; nil while it is under
    /// way - `finish()` says it arrived, never a value that stands there.
    /// Design: docs/design/core/channels.md#an-engine-that-animates
    private(set) var sent = 0
    var ended: HostMotionResult? = .reached

    /// A destination was written for the engine to bring the value to.
    func sets() {
        sent &+= 1
        ended = nil
    }

    /// The state's count of writes as it was put somewhere at once: until it is written again, nothing is the
    /// animator's to do.
    var putAt: Int?

    init(changed: @escaping @MainActor (Int?) -> Void) {
        self.changed = changed
    }

    /// What views declare for the state came to the engine `id`, or to none: the movements handed to the one
    /// before end `ending` - `.detached` as it left, `.superseded` as a disagreement took them - and the state
    /// takes its movement over or gives it back.
    func settle(_ id: Int?, ending: HostMotionResult) {
        guard engine != id else { return }

        end(ending, afterPresentation: false)
        (engine, live, putAt) = (id, nil, nil)
        changed(id)
    }

    /// Opens a call and answers its token.
    func open() -> Int {
        calls &+= 1
        live = calls
        return calls
    }

    /// Whether a movement handed to the engine waits for its end.
    var holdsRuns: Bool { !runs.isEmpty }

    /// Closes the call under way: its token is void from here, finished or not.
    func close() {
        (live, finished) = (nil, nil)
    }

    /// Closes the call `token` as its movement finished.
    func finish(_ token: Int) {
        if live == token { (live, finished) = (nil, token) }
    }

    /// Whether `token` is the call under way.
    func admits(_ token: Int) -> Bool { live == token }

    /// Books a movement handed to the engine, to be answered as the engine finishes.
    func book(_ run: MotionRun) {
        runs.append(Renderer.shared.book { run.land($0) })
    }

    /// Answers every movement handed to the engine `result`: once the host has shown the frame, or at once - and,
    /// superseded or detached, those waiting for a frame that never shows their value.
    /// Design: docs/design/core/channels.md#an-engine-that-animates
    func end(_ result: HostMotionResult, afterPresentation: Bool) {
        let board = Renderer.shared.board
        presenting.removeAll { id in !board.finished.contains { $0.completion == id } }
        var ended = runs
        runs = []
        if result == .superseded || result == .detached {
            board.finished.removeAll { presenting.contains($0.completion) }
            (ended, presenting) = (presenting + ended, [])
        }
        for id in ended {
            if afterPresentation {
                board.finished.append(HostFinishedMotion(completion: id, result: result))
                presenting.append(id)
            } else {
                HostBoundary.complete(id, as: result)
            }
        }
    }
}

/// An engine declared a state's animator: what it is weighed by with the laws declared for the state, and its
/// frame as the engine it is armed as.
/// Design: docs/design/core/channels.md#an-engine-that-animates
@MainActor
struct AnimatorDeclaration {
    /// The state it animates, as what views declare for it is keyed, and the state itself, known weakly.
    let key: MotionDeclarations.Key
    weak var owner: (any AnyStateStorage)?

    /// Why what it was given takes no animator, said after where it stands; nil where it takes one.
    var refused: String?

    /// One frame of it, as the engine armed under the number given.
    let run: @MainActor (Int, EngineCycle) -> EngineAnswer
}

extension State.Storage where Value: ChannelValue {
    /// The engine that animates this state, made as one is first declared.
    var madeAnimatingEngine: AnimatingEngine {
        if let made = animatingEngine { return made }

        let made = AnimatingEngine { [weak self] id in self?.animatorChanged(to: id) }
        animatingEngine = made
        return made
    }

    /// The engine that animates this state changed, to `id` or to none. One that came takes the state over from
    /// where the host shows the value, as fast as it goes there - its law crossing, the host ends what it walks of
    /// the state and leaves a number a hand holds to the hand; one gone leaves whoever still shows the state at
    /// its destination, and the next destination travels under the state's law.
    /// Design: docs/design/core/channels.md#an-engine-that-animates
    func animatorChanged(to id: Int?) {
        guard imageIsChannel, var lanes = channelLanes else { return }

        if id == nil {
            lanes.value = lanes.destination
            lanes.velocity = ChannelLanes<Value>.still
        } else if let shown = shownChannel?.sample, let value = Value(carried: .lanes(shown.value)),
                  shown.velocity.count == Value.lanes {
            lanes.value = value
            lanes.velocity = shown.velocity
        }
        lanes.law = settled(Array(0..<max(Value.lanes, 1)))
        lay([.value, .velocity, .law], of: lanes)
        if lanes.value != lanes.destination || lanes.velocity != ChannelLanes<Value>.still { animatingEngine?.sets() }
        askForRender()
    }

    /// One frame of the animator armed as the engine `id`: `run` handed a token good for this call. An engine the
    /// declarations did not settle on stands idle. Where the user asks for less motion the value is landed here
    /// and the author's arithmetic is not run.
    func animate(
        _ cycle: EngineCycle, as id: Int, _ run: @MainActor (EngineCycle, EngineMotion<Value>) -> EngineAnswer
    ) -> EngineAnswer {
        guard imageIsChannel, madeAnimatingEngine.engine == id, madeAnimatingEngine.putAt != stamp else { return .wait }

        let motion = EngineMotion(storage: self, token: madeAnimatingEngine.open())
        defer { madeAnimatingEngine.close() }

        if cycle.reducesMotion {
            motion.finish()
            return .wait
        }
        return run(cycle, motion)
    }

    /// Offers where the engine put the value as this frame's sample: published with every animator's, once they
    /// have all run.
    func offerSample(of lanes: ChannelLanes<Value>) {
        guard let image, case .lanes(let numbers) = lanes.carried(in: .current) else { return }

        let width = Value.lanes
        let sample = ChannelSample(
            value: Array(numbers[0..<width]), destination: Array(numbers[width..<(width * 2)]),
            velocity: Array(numbers[(width * 2)..<(width * 3)]))
        Renderer.shared.board.offer { [weak image] in image?.took(sample) }
    }

    /// Hands a destination to the engine that animates this state, as `move(to:)` does: written - a newer one
    /// ends the movements handed over before it - and the movement answered as the engine finishes.
    func handToTheEngine(_ target: Value) -> MotionRun {
        write(target)
        askForRender()
        let run = MotionRun()
        madeAnimatingEngine.book(run)
        return run
    }

    /// Puts an engine's state at `target` with no movement: where it is and where it is going, still, the
    /// movements handed to the engine before it over - answered once the host has shown it there.
    func put(_ target: Value) -> MotionRun {
        snap(target)
        madeAnimatingEngine.putAt = stamp
        madeAnimatingEngine.sets()
        madeAnimatingEngine.ended = .reached
        if let lanes = channelLanes { offerSample(of: lanes) }
        askForRender()

        let run = MotionRun()
        madeAnimatingEngine.book(run)
        madeAnimatingEngine.end(.reached, afterPresentation: true)
        return run
    }

    /// Stops what the engine left open with the whole state at rest: whoever waits hears `.stopped`, nothing is
    /// written, and the engine idles until the state is written again. A write it never finished is left open though
    /// nobody waits for it by name: a presentation change does, and hears of it in the turn asked for.
    func stopTheEngineAtRest() {
        guard let animating = animatingEngine, animating.holdsRuns || animating.ended == nil else { return }

        animating.end(.stopped, afterPresentation: false)
        (animating.putAt, animating.ended) = (stamp, .stopped)
        Renderer.shared.setNeedsTurn()
    }

    /// Stops the engine's movement where it stands, still: whoever waits hears `.stopped`, the state is put where
    /// the value is - its fields and whoever keeps it follow - and the engine idles until it is written again.
    func stopTheEngine() {
        guard let lanes = channelLanes else { return }

        animatingEngine?.end(.stopped, afterPresentation: false)
        snap(lanes.value)
        (madeAnimatingEngine.putAt, madeAnimatingEngine.ended) = (stamp, .stopped)
        if let stood = channelLanes { offerSample(of: stood) }
        askForRender()
    }
}

extension Binding where Value: ChannelValue {
    /// This binding's state declared animated by an engine running `run`. An engine animates a whole state of its
    /// own destinations: a part of one, or a conversion's result, is refused where the engine is armed.
    func animator(
        _ run: @escaping @MainActor (EngineCycle, EngineMotion<Value>) -> EngineAnswer
    ) -> AnimatorDeclaration {
        let (lender, lent) = lends
        var declared = AnimatorDeclaration(
            key: MotionDeclarations.Key(state: ObjectIdentifier(lender), part: nil), owner: lender as? any AnyStateStorage,
            run: { _, _ in .wait })
        let name = "`\((lender as? any AnyStateStorage)?.authorName ?? "a state")`"

        if lent != nil {
            declared.refused = "animates a whole state, and was given one part of \(name): it stands idle."
            return declared
        }

        let storage = storage
        if storage.conversion != nil {
            declared.refused = "animates a whole state, and was given a conversion's result: it stands idle."
            return declared
        }
        _ = storage.madeAnimatingEngine
        return AnimatorDeclaration(
            key: declared.key, owner: storage, run: { id, cycle in storage.animate(cycle, as: id, run) })
    }
}

extension ModifiableElement {
    /// The engine that animates a state: on the host's frames it says where
    /// the value stands and how fast it goes, until it finishes.
    ///
    ///     @State private var ball = 0.0
    ///
    ///     Rectangle()
    ///         .translationY($ball)
    ///         .engine(animating: $ball) { cycle, motion in
    ///             let step = (motion.destination - motion.value) * min(cycle.elapsedSeconds * 12, 1)
    ///             guard abs(motion.destination - motion.value) > 0.5 else {
    ///                 motion.finish()
    ///                 return .wait
    ///             }
    ///             motion.update(value: motion.value + step, velocity: step / max(cycle.elapsedSeconds, 0.001))
    ///             return .again
    ///         }
    ///
    /// While its view stands the engine is what moves the state: a
    /// destination written is its to animate to, and the host shows each
    /// frame it says. It runs when the destination is written, and again
    /// each frame it answers `.again`; `.wait` waits for the next
    /// destination, it does not say the value arrived - `finish()` does.
    /// Where the user asks for less motion the value is put at its
    /// destination for it.
    ///
    /// A state has one animator, and beside it no `.motionLaw(_:for:)`:
    /// while two stand, none animates - the state's writes land at once, a
    /// movement of it is refused, and both places are said. Its view gone,
    /// the movements handed to it end `.detached`, whoever still shows the
    /// state stands at its destination, and the next one travels under the
    /// state's law.
    ///
    /// - Parameters:
    ///   - state: the state it animates, `$x` - a whole state.
    ///   - priority: where it comes among the animators, ascending. 0 unless said.
    ///   - run: one frame, handed the instant and the movement.
    public func engine<Value: ChannelValue>(
        animating state: Binding<Value>,
        priority: Double = 0,
        _ run: @escaping @MainActor (EngineCycle, EngineMotion<Value>) -> EngineAnswer
    ) -> Modified {
        let animator = state.animator(run)
        guard animator.refused == nil else {
            return modified {
                $0.engines.append(EngineDeclaration(follows: [], animates: animator, priority: priority, run: { _ in .wait }))
            }
        }

        let storage = state.storage
        let consumed = ConsumedChannel(of: state)
        return modified {
            $0.engines.append(EngineDeclaration(
                follows: [storage], consumes: [consumed], animates: animator, priority: priority, run: { _ in .wait }))
        }
    }
}
