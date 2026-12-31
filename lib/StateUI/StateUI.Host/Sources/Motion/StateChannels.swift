// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What a state channel gives its controls and the core after the animator advances.
@_spi(Host) public struct StateChannelOutput {
    /// The state's number.
    public let state: Int32

    /// How the controls wear the state.
    public let attachment: HostStateAttachment

    /// Where the state's channel stands.
    public let standing: HostChannelLanes

    /// What the core hears of it; nil where it hears nothing.
    public let reported: HostChannelLaneGroups?

    /// Who moved it: the channel's animation, the user taking the value, the program stopping it.
    public let origin: WriteOrigin
}

/// How one awaited animation of a state ended.
@_spi(Host) public struct StateChannelCompletion: Equatable {
    /// The waiter the core is to answer.
    public let id: Int

    /// How its run ended.
    public let result: HostMotionResult

    /// The answer `result` for the waiter `id`.
    public init(id: Int, result: HostMotionResult) {
        self.id = id
        self.result = result
    }
}

/// One channel per host-carried `@State`, shared by every control bound to it.
/// Design: docs/design/host/motion.md#state-channels
@_spi(Host) @MainActor public final class StateChannels {
    private let animator: Animator
    private var channels: [Int32: StateChannel] = [:]

    /// How many consumers each state has: a channel lives while any does.
    private var consumers: [Int32: Int] = [:]

    /// The states a consumer let go since the last settling, whose channels go if none took them again.
    private var letGo: Set<Int32> = []
    private var outputs: [StateChannelOutput] = []
    private var completions: [StateChannelCompletion] = []

    /// The law a number of a state comes to rest under where nothing names one, as the core says it; nil where the
    /// core says none - the channel's own then.
    var restingLaw: (_ state: Int32, _ lane: Int) -> MotionLaw? = { _, _ in nil }

    /// Whether an engine of the application's animates a state, as the core says it.
    var engineAnimates: (_ state: Int32) -> Bool = { _ in false }

    /// State channels whose animations `animator` advances.
    public init(animator: Animator) {
        self.animator = animator
    }

    /// Whether any channel's animation is under way.
    public var isActive: Bool { channels.values.contains(where: \.isActive) }

    /// How many states have a channel.
    public var count: Int { channels.count }

    /// How many entries the channels' tables hold.
    var entries: Int { channels.count + consumers.count + letGo.count + outputs.count + completions.count }

    /// Told what becomes of a state's run, or of a write a hand holds back, which lanes travel in it, and by which crossing of
    /// the state it came, where one is being taken: what watches the movements a change started.
    var watching: ((_ state: Int32, _ run: Int, _ lanes: [Int], _ crossing: Int?, _ news: StateRunNews) -> Void)?
    private var crossing: Int?

    /// The value a bound property draws, opening the state's channel for its first consumer.
    public func standingValue(
        for attachment: HostStateAttachment,
        from carried: CarriedForm,
        now: Double,
        reducesMotion: Bool
    ) -> CarriedForm {
        guard attachment.door == .animated,
              let incoming = HostBoundary.channelLanes(from: carried)
        else { return carried }

        let channel: StateChannel

        // The channel is known by its state whole, whatever lane the property asking wears.
        if let existing = channels[attachment.state] {
            if attachment.lane == nil { existing.attachment = attachment }
            channel = existing
        } else if consumers[attachment.state] == nil {
            // No consumer, no channel: a value read for an element that wears nothing is the state's own.
            return carried
        } else {
            let state = attachment.state
            channel = StateChannel(
                attachment: attachment.whole,
                standing: incoming,
                animator: animator,
                now: now,
                reducesMotion: reducesMotion,
                watch: { [weak self] run, lanes, news in
                    guard let self else { return }
                    watching?(state, run, lanes, crossing, news)
                },
                emit: emit)
            channels[attachment.state] = channel
        }

        return HostBoundary.value(of: channel.standing)
    }

    /// Where one lane of the state `state` stands at `now`, and how fast it goes - `lane`, or the only one where
    /// none is named; nil where the state has no channel, no such lane, or several with none named.
    func standing(of state: Int32, lane: Int? = nil, now: Double) -> (value: Double, velocity: Double)? {
        guard let channel = channels[state], let lane = lane ?? (channel.value.count == 1 ? 0 : nil),
              channel.value.indices.contains(lane)
        else { return nil }

        for number in channel.runs.keys.sorted() {
            guard let place = channel.runs[number]?.lanes.firstIndex(of: lane),
                  let animation = animator.animation(for: .state(state, run: number))
            else { continue }
            let position = animation.position(at: now)
            guard position.value.indices.contains(place), position.velocity.indices.contains(place) else { continue }
            return (position.value[place], position.velocity[place])
        }
        return (channel.value[lane], channel.velocity[lane])
    }

    /// Applies a sparse StateUI cycle change to the channel it names.
    public func receive(
        _ change: HostStateChange,
        now: Double,
        reducesMotion: Bool
    ) {
        guard let channel = channels[change.state],
              let incoming = HostBoundary.channelLanes(from: change.value)
        else { return }

        crossing = change.crossing
        defer { crossing = nil }
        // A program's write of a lane a hand holds takes it from the hand first, unless the hand waits for it; a
        // value that is another model's now, or an engine of the application's taking the state over as its law
        // crosses, takes every lane, from a hand that waits too - and what the host animates of it ends where it
        // stands.
        // Design: docs/design/core/channels.md#an-engine-that-animates
        let engineTakes = channel.namesTheLaw(change.changed) && engineAnimates(change.state)
        let taken = change.renewed || engineTakes ? channel.heldLanes : channel.interrupted(by: change.changed)
        if !taken.isEmpty {
            channel.sample(now: now, emit: emit)
            interrupts?(change.state, taken)
            if !engineTakes { channel.drop(taken) }
        }
        if engineTakes { channel.yieldToTheEngine(now: now, emit: emit) }

        channel.receive(
            incoming,
            changed: change.changed,
            now: now,
            reducesMotion: reducesMotion,
            emit: emit)
    }

    /// Takes the values an animator advance gave, said once a channel.
    public func follow(_ steps: [AnimationStep]) {
        var moved: [Int32: [(run: Int, step: AnimationStep)]] = [:]

        for step in steps {
            guard case .state(let number, let run) = step.target else { continue }
            moved[number, default: []].append((run, step))
        }

        for number in moved.keys.sorted() {
            guard let channel = channels[number], let runs = moved[number] else { continue }

            channel.follow(runs, emit: emit)
        }
    }

    /// A consumer takes `state`: a control tying one of its properties to it.
    public func attach(_ state: Int32) {
        consumers[state, default: 0] += 1
    }

    /// A consumer lets go of `state`. Its channel goes with the last one as the change that took it is settled
    /// (`settle()`), so a consumer that leaves one element for another in one patch never ends it.
    /// Design: docs/design/host/motion.md#state-channels
    public func detach(_ state: Int32) {
        guard let count = consumers[state] else { return }

        if count > 1 {
            consumers[state] = count - 1
        } else {
            consumers[state] = nil
            letGo.insert(state)
        }
    }

    /// Settles the consumers a patch, or an element leaving, changed: a channel nobody took again goes at once,
    /// its runs with it and nothing said - the core, which counted the same consumers, answers their waiters.
    /// Design: docs/design/host/motion.md#state-channels
    public func settle() {
        for state in letGo.sorted() where consumers[state] == nil {
            channels.removeValue(forKey: state)?.end()
        }
        letGo.removeAll(keepingCapacity: true)
    }

    /// What presents the channels ends, while the application goes on in another runtime, whose channels know nothing of the
    /// runs of these: every movement waited for is over, its last receiver gone.
    func endPresentation(for core: CoreLink) {
        for each in takeCompletions() { _ = core.complete(each.id, as: each.result) }
        var waiters: Set<Int> = []
        for channel in channels.values {
            waiters.formUnion(channel.runs.values.compactMap(\.completion))
            waiters.formUnion(channel.deferred.values.compactMap(\.completion))
        }
        for id in waiters.sorted(by: >) { _ = core.complete(id, as: .detached) }
    }

    /// The user takes the state at `value` on a two-way control; its animation stops there. A control that
    /// wears one lane takes that lane alone, and the others travel on.
    @discardableResult
    public func take(_ value: [Double], through attachment: HostStateAttachment) -> Bool {
        guard attachment.door == .animated, attachment.direction != .out, let channel = channels[attachment.state] else {
            return false
        }
        if let lane = attachment.lane { return channel.take(lane: lane, at: value, emit: emit) }
        return channel.take(value, emit: emit)
    }

    /// What a program's write of lanes a hand holds asks before it lands: whoever holds them lets them go.
    /// Design: docs/design/host/motion.md#a-lane-a-hand-holds
    public var interrupts: ((_ state: Int32, _ lanes: [Int]) -> Void)?

    /// Where `state`'s lanes stand: as the last frame showed them, or - given `now` - with its runs brought there
    /// first. Nil for a state with no channel.
    public func standing(_ state: Int32, now: Double? = nil) -> HostChannelLanes? {
        guard let channel = channels[state] else { return nil }

        if let now { channel.sample(now: now, emit: emit) }
        return channel.standing
    }

    /// A hand holds `lanes` of `state`, each shown where the hand holds it; `defers` says a program's write of one
    /// waits for the hand to let go. Whether the state has a channel to hold.
    @discardableResult
    public func hold(_ state: Int32, _ lanes: [HeldLane], defers: Bool = false) -> Bool {
        guard let channel = channels[state] else { return false }

        channel.hold(lanes, defers: defers, emit: emit)
        return true
    }

    /// The hand lets `lanes` of `state` go, on together as one run under `law` - where none is given, each number
    /// under the law the core says it rests under, the numbers of one law on together, never a command's the
    /// channel last carried. Whether the state has a channel.
    @discardableResult
    public func release(
        _ state: Int32, _ lanes: [ReleasedLane], under law: MotionLaw? = nil, now: Double, reducesMotion: Bool
    ) -> Bool {
        guard let channel = channels[state] else { return false }

        channel.release(
            lanes, under: law, resting: { [restingLaw] in restingLaw(state, $0) }, now: now, reducesMotion: reducesMotion,
            emit: emit)
        return true
    }

    /// The lanes of `state` a hand holds.
    public func held(_ state: Int32) -> [Int] {
        channels[state]?.held.keys.sorted() ?? []
    }

    /// Takes values emitted since the previous take.
    public func takeFrames() -> [StateChannelOutput] {
        defer { outputs.removeAll(keepingCapacity: true) }
        return outputs
    }

    /// Takes the completions emitted since the previous take.
    public func takeCompletions() -> [StateChannelCompletion] {
        defer { completions.removeAll(keepingCapacity: true) }
        return completions
    }

    private func emit(
        _ channel: StateChannel, report reported: HostChannelLaneGroups?, answered: [StateChannelCompletion], origin: WriteOrigin
    ) {
        outputs.append(StateChannelOutput(
            state: channel.attachment.state,
            attachment: channel.attachment,
            standing: channel.standing,
            reported: reported,
            origin: origin))

        completions.append(contentsOf: answered)
    }
}
