// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// What becomes of a run of a state's channel, or of a write a hand holds back, each by its number.
enum StateRunNews {
    /// A run sets out, or a write waits for the hand holding its lane.
    case born

    /// The lanes were put where they were sent at once, by no run.
    case landed

    /// The hand let go: what waited sets out as the run numbered so.
    case goesOn(as: Int)

    /// It is over, as its waiter would be answered.
    case ended(HostMotionResult)
}

/// What a channel says after a change: itself, what the core hears, the waiters answered, and who moved it.
typealias StateChannelEmit = (StateChannel, HostChannelLaneGroups?, [StateChannelCompletion], WriteOrigin) -> Void

/// One state's channel: its animated value, traveling in runs - the lanes one write sent on together, each an
/// animation of its own - so a write of some lanes leaves the other lanes' travel and their waiter as they were.
/// Design: docs/design/host/motion.md#a-channel-lane-by-lane
@MainActor
final class StateChannel {
    var attachment: HostStateAttachment

    let animator: Animator
    var value: [Double]
    var destination: [Double]
    var velocity: [Double]
    var law: MotionLaw
    var stopped: UInt64

    /// The runs under way by number, and the last number given.
    var runs: [Int: Run] = [:]
    var numbered = 0

    /// Lanes traveling together, and the waiter their arrival answers.
    struct Run {
        var lanes: [Int]
        var completion: Int?
    }

    /// The lanes a hand holds - whether a program's write of one waits for the hand to let go - and what the
    /// program sent a lane it holds: where, under which motion, and the waiter of that write.
    /// Design: docs/design/host/motion.md#a-lane-a-hand-holds
    var held: [Int: Bool] = [:]
    var deferred: [Int: Deferred] = [:]

    /// One lane's write that waits for the hand, numbered among the channel's runs: what waits for it waits by its number.
    /// The lanes of one write - known by the first of their numbers, `write` - go on as one run.
    struct Deferred {
        let number: Int
        let write: Int
        var destination: Double
        var law: MotionLaw
        var completion: Int?
    }

    /// Whether any run of this channel is under way.
    var isActive: Bool { !runs.isEmpty }

    /// Told what becomes of a run, or of a write a hand holds back, by its number, and of which of its lanes: a run cut
    /// short ends for those taken out of it, and goes on with the rest.
    let watch: (Int, [Int], StateRunNews) -> Void

    init(
        attachment: HostStateAttachment,
        standing: HostChannelLanes,
        animator: Animator,
        now: Double,
        reducesMotion: Bool,
        watch: @escaping (Int, [Int], StateRunNews) -> Void,
        emit: StateChannelEmit
    ) {
        self.attachment = attachment
        self.animator = animator
        self.watch = watch
        value = standing.value
        destination = standing.destination
        velocity = standing.velocity
        law = standing.law
        stopped = standing.stopped

        aim(
            Array(value.indices),
            at: standing,
            stated: Array(value.indices),
            usesCompletion: true,
            now: now,
            reducesMotion: reducesMotion,
            emit: emit)
    }

    /// The channel's lanes as they stand; the waiter the newest run's.
    var standing: HostChannelLanes {
        HostChannelLanes(
            value: value,
            destination: destination,
            velocity: velocity,
            law: law,
            completion: runs.keys.max().flatMap { runs[$0]?.completion },
            stopped: stopped)
    }

    func receive(
        _ incoming: HostChannelLanes,
        changed: UInt64,
        now: Double,
        reducesMotion: Bool,
        emit: StateChannelEmit
    ) {
        guard incoming.value.count == value.count else { return }
        let width = value.count
        let all = Array(value.indices)

        func names(_ lane: Int) -> Bool { changed & (UInt64(1) << UInt64(min(lane, 63))) != 0 }
        func named(from first: Int) -> [Int] { all.filter { names(first + $0) } }

        var values = named(from: 0)
        var destinations = named(from: width)
        var velocities = named(from: width * 2)
        let changedCompletion = names((width * 3) + 3)
        let changedStop = names((width * 3) + 4)

        // A stop that names lanes stops those alone, where the program says they stand; one that names none
        // stops every lane where it stands.
        // Design: docs/design/host/motion.md#a-stop
        let stopsNamed = changedStop && !values.isEmpty

        // A lane a hand holds stays under the hand: where the program sent it waits for the hand to let go, and
        // a stop of it lets what waited go.
        if !held.isEmpty {
            var ended: [StateChannelCompletion] = []
            let write = numbered + 1
            for lane in Set(values + destinations).sorted() where held[lane] != nil {
                let former = deferred[lane]
                let before = former?.completion
                if stopsNamed {
                    deferred[lane] = nil
                } else {
                    numbered += 1
                    deferred[lane] = Deferred(
                        number: numbered, write: write, destination: incoming.destination[lane], law: incoming.law,
                        completion: changedCompletion ? incoming.completion : nil)
                    destination[lane] = incoming.destination[lane]
                    watch(numbered, [lane], .born)
                }
                if let former { watch(former.number, [lane], .ended(stopsNamed ? .stopped : .superseded)) }
                // A write a later one takes a lane from is answered at once, as a run cut short is; a waiter
                // answered hears nothing more, so the lanes that write keeps wait on as they are.
                if let before, before != deferred[lane]?.completion {
                    ended += answer(before, as: stopsNamed ? .stopped : .superseded)
                }
            }
            if !ended.isEmpty { emit(self, nil, ended, .program) }
            values.removeAll { held[$0] != nil }
            destinations.removeAll { held[$0] != nil }
            velocities.removeAll { held[$0] != nil }
        }

        if changedStop {
            let stopping = stopsNamed ? values : all.filter { held[$0] == nil }
            sample(now: now, emit: emit)
            halt(stopping, as: .stopped, emit: emit)
            // Put before anything is said: what the core hears of a stopped lane is where it stopped.
            for lane in stopping {
                if stopsNamed { value[lane] = incoming.value[lane] }
                destination[lane] = value[lane]
                velocity[lane] = 0
            }
            law = incoming.law
            stopped = incoming.stopped
            emit(self, .position, [], .program)
        }

        if !values.isEmpty {
            sample(now: now, emit: emit)
            halt(values, as: .superseded, emit: emit)
            for lane in values {
                value[lane] = incoming.value[lane]
                destination[lane] = incoming.destination[lane]
                velocity[lane] = incoming.velocity[lane]
            }
            law = incoming.law
            stopped = incoming.stopped
        }

        if !destinations.isEmpty {
            aim(
                destinations,
                at: incoming,
                stated: velocities,
                usesCompletion: changedCompletion,
                now: now,
                reducesMotion: reducesMotion,
                emit: emit)
        } else if !velocities.isEmpty {
            aim(
                velocities,
                at: incoming,
                stated: velocities,
                usesCompletion: false,
                now: now,
                reducesMotion: reducesMotion,
                emit: emit)
        } else {
            law = incoming.law
            stopped = incoming.stopped
            // A number put somewhere at once, going where it was going: where it stands now is said, the program's.
            if values.isEmpty { emit(self, nil, [], .animation) } else { emit(self, .position, [], .program) }
        }
    }

    /// Whether `changed` names the lanes of the law.
    func namesTheLaw(_ changed: UInt64) -> Bool {
        let first = value.count * 3
        return (first..<(first + 3)).contains { changed & (UInt64(1) << UInt64(min($0, 63))) != 0 }
    }

    /// Ends `.superseded`, where they stand, the runs of every lane, and what a program sent a lane waiting for the
    /// hand - the hand loses it: an engine took the state over.
    func yieldToTheEngine(now: Double, emit: StateChannelEmit) {
        let waiting = Set(held.keys.compactMap { deferred[$0]?.completion }).sorted()
        drop(heldLanes)
        if !waiting.isEmpty {
            emit(self, nil, waiting.flatMap { answer($0, as: .superseded) }, .program)
        }

        let animated = Set(runs.values.flatMap(\.lanes)).sorted()
        guard !animated.isEmpty else { return }

        sample(now: now, emit: emit)
        halt(animated, as: .superseded, emit: emit)
        for lane in animated {
            destination[lane] = value[lane]
            velocity[lane] = 0
        }
    }

    /// Ends the channel as its last consumer leaves: every run stops, unanswered, and no write waits for a hand.
    func end() {
        drop(heldLanes, as: .detached)
        for number in runs.keys.sorted() {
            animator.halt(.state(attachment.state, run: number))
            watch(number, runs[number]?.lanes ?? [], .ended(.detached))
        }
        runs.removeAll()
    }

    /// Takes where the animator put each run - a frame on the way, or the landing - and says it once.
    func follow(_ steps: [(run: Int, step: AnimationStep)], emit: StateChannelEmit) {
        var landed = false
        var answered: [StateChannelCompletion] = []

        for (number, step) in steps {
            guard let run = runs[number] else { continue }

            guard !step.rested else {
                animator.halt(.state(attachment.state, run: number))
                runs[number] = nil
                for lane in run.lanes {
                    value[lane] = destination[lane]
                    velocity[lane] = 0
                }
                landed = true
                if let completion = run.completion { answered += answer(completion, as: .reached) }
                watch(number, run.lanes, .ended(.reached))
                continue
            }

            for (index, lane) in run.lanes.enumerated() {
                value[lane] = step.value[index]
                velocity[lane] = step.velocity[index]
            }
        }

        emit(self, landed ? .position : .frame, answered, .animation)
    }

    /// Stops every lane where the user holds the value.
    @discardableResult
    func take(_ taken: [Double], emit: StateChannelEmit) -> Bool {
        guard taken.count == value.count else { return false }

        halt(Array(value.indices), as: .superseded, emit: emit)
        value = taken
        destination = taken
        velocity = Array(repeating: 0, count: taken.count)
        emit(self, .position, [], .user)
        return true
    }

    /// Stops one lane where the user holds it: the run it traveled in answers its waiter once and goes on with
    /// the lanes it keeps.
    @discardableResult
    func take(lane: Int, at taken: [Double], emit: StateChannelEmit) -> Bool {
        guard taken.count == 1, value.indices.contains(lane) else { return false }

        halt([lane], as: .superseded, emit: emit)
        value[lane] = taken[0]
        destination[lane] = taken[0]
        velocity[lane] = 0
        emit(self, .position, [], .user)
        return true
    }

    /// Sends `lanes` on to where `incoming` says, under its law, as one run: from where they stand, at the speed
    /// stated for a lane `stated` names and at their own otherwise; a run they leave travels on without them.
    func aim(
        _ lanes: [Int],
        at incoming: HostChannelLanes,
        stated: [Int],
        usesCompletion: Bool,
        now: Double,
        reducesMotion: Bool,
        emit: StateChannelEmit
    ) {
        sample(now: now, emit: emit)
        halt(lanes, as: .superseded, emit: emit)

        law = incoming.law
        stopped = incoming.stopped
        for lane in lanes { destination[lane] = incoming.destination[lane] }

        send(
            lanes,
            at: lanes.map { stated.contains($0) ? incoming.velocity[$0] : velocity[$0] },
            under: law,
            completion: usesCompletion ? incoming.completion : nil,
            by: .animation,
            now: now,
            reducesMotion: reducesMotion,
            emit: emit)
    }

    /// Sends `lanes`, out of every run, on from where they stand to their destinations as one run under `law`,
    /// each setting out at its velocity in `velocities`, and says so as `origin`'s.
    func send(
        _ lanes: [Int],
        at velocities: [Double],
        under law: MotionLaw,
        completion: Int?,
        by origin: WriteOrigin,
        now: Double,
        reducesMotion: Bool,
        emit: StateChannelEmit
    ) {
        let animation = Animation(
            from: lanes.map { value[$0] },
            destination: lanes.map { destination[$0] },
            velocity: velocities,
            law: law,
            began: now,
            colorsAt: attachment.laneKind == .color && lanes.count == 4 ? [0] : [])
        for (index, lane) in lanes.enumerated() { velocity[lane] = animation.velocity[index] }

        // There already, under a motion that does not animate, or with less motion asked for: put there at once.
        if animation.arrives || !law.animates || reducesMotion {
            for lane in lanes {
                value[lane] = destination[lane]
                velocity[lane] = 0
            }
            let answered = completion.map { answer($0, as: .reached) } ?? []
            watch(0, lanes, .landed)
            emit(self, .position, answered, origin)
            return
        }

        numbered += 1
        runs[numbered] = Run(lanes: lanes, completion: completion)
        animator.start(animation, for: .state(attachment.state, run: numbered))
        watch(numbered, lanes, .born)
        emit(self, .position, [], origin)
    }

    /// Takes `lanes` out of the runs they travel in, where they stand: a run cut short answers its waiter `result`
    /// once and travels on with the lanes it keeps, its own animation narrowed to them.
    func halt(_ lanes: [Int], as result: HostMotionResult, emit: StateChannelEmit) {
        for number in runs.keys.sorted() {
            guard let run = runs[number] else { continue }

            let kept = run.lanes.indices.filter { !lanes.contains(run.lanes[$0]) }
            guard kept.count < run.lanes.count else { continue }

            if let completion = run.completion {
                emit(self, nil, answer(completion, as: result), .animation)
            }
            watch(number, run.lanes.filter(lanes.contains), .ended(result))

            let target = AnimationTarget.state(attachment.state, run: number)
            guard !kept.isEmpty, let animation = animator.animation(for: target) else {
                animator.halt(target)
                runs[number] = nil
                continue
            }

            animator.start(
                Animation(
                    from: kept.map { animation.from[$0] },
                    destination: kept.map { animation.destination[$0] },
                    velocity: kept.map { animation.velocity[$0] },
                    law: animation.law,
                    began: animation.began),
                for: target)
            runs[number] = Run(lanes: kept.map { run.lanes[$0] }, completion: nil)
        }
    }

    private func answer(_ id: Int, as result: HostMotionResult) -> [StateChannelCompletion] {
        if result == .reached {
            if runs.values.contains(where: { $0.completion == id })
                || deferred.values.contains(where: { $0.completion == id }) { return [] }
        } else {
            for key in runs.keys.sorted() where runs[key]?.completion == id { runs[key]?.completion = nil }
            for key in deferred.keys.sorted() where deferred[key]?.completion == id { deferred[key]?.completion = nil }
        }
        return [StateChannelCompletion(id: id, result: result)]
    }

    /// Brings every run to where it stands at `now`, before a change lands.
    func sample(now: Double, emit: StateChannelEmit) {
        let steps = runs.keys.sorted().compactMap { number -> (run: Int, step: AnimationStep)? in
            let target = AnimationTarget.state(attachment.state, run: number)
            guard let animation = animator.animation(for: target) else { return nil }

            let position = animation.position(at: now)
            return (number, AnimationStep(
                target: target, value: position.value, velocity: position.velocity, rested: position.rested))
        }

        guard !steps.isEmpty else { return }

        follow(steps, emit: emit)
    }
}
