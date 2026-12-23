// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI

/// One lane of a state a hand holds: which, where the hand holds it, and where it would come to rest let go now.
/// Design: docs/design/host/motion.md#a-lane-a-hand-holds
@_spi(Host) public struct HeldLane: Equatable, Sendable {
    /// The lane's place among the state's numbers.
    public let lane: Int

    /// Where the hand holds it: what is shown.
    public let value: Double

    /// Where it would rest: what the state is told it is going to.
    public let destination: Double

    /// The lane `lane` held at `value`, bound for `destination`.
    public init(lane: Int, value: Double, destination: Double) {
        self.lane = lane
        self.value = value
        self.destination = destination
    }
}

/// One lane of a state a hand lets go: which, where it sets out from, where it goes, and how fast it sets out.
/// Design: docs/design/host/motion.md#a-lane-a-hand-holds
@_spi(Host) public struct ReleasedLane: Equatable, Sendable {
    /// The lane's place among the state's numbers.
    public let lane: Int

    /// Where it sets out from: where the hand left it, or - a lane that stays - where it rests.
    public let from: Double

    /// Where it goes.
    public let destination: Double

    /// How fast it sets out, in units a second.
    public let velocity: Double

    /// The lane `lane` going from `from` to `destination`, setting out at `velocity`.
    public init(lane: Int, from: Double, destination: Double, velocity: Double) {
        self.lane = lane
        self.from = from
        self.destination = destination
        self.velocity = velocity
    }
}

extension StateChannel {
    /// A hand holds `lanes`: each leaves the run it travels in - which goes on with the lanes it keeps - and is
    /// shown where the hand holds it, standing still, bound for where it would rest. A lane the program wrote
    /// while held keeps the program's destination. `defers` says a program's write of one waits for the hand.
    func hold(_ lanes: [HeldLane], defers: Bool, emit: StateChannelEmit) {
        halt(lanes.map(\.lane), as: .superseded, emit: emit)

        var named = false
        for each in lanes where value.indices.contains(each.lane) {
            held[each.lane] = defers
            value[each.lane] = each.value
            velocity[each.lane] = 0
            if deferred[each.lane] == nil, destination[each.lane] != each.destination {
                destination[each.lane] = each.destination
                named = true
            }
        }
        emit(self, named ? .position : .frame, [], .user)
    }

    /// The hand lets `lanes` go: each sets out from where it was left for its destination at its speed, together as
    /// one run under `law` - where none is given, each number under the law `resting` says it rests under, the
    /// numbers of one law together, said as they stand once all set out. A lane the program wrote while held goes
    /// where the program sent it instead, under that write's own motion, the lanes of one write together as one run
    /// that answers its waiter.
    func release(
        _ lanes: [ReleasedLane], under law: MotionLaw?, resting: (Int) -> MotionLaw? = { _ in nil }, now: Double,
        reducesMotion: Bool, emit: StateChannelEmit
    ) {
        // A lane let go with no hold before it - a wheel's notch - leaves the run it travels in here.
        halt(lanes.map(\.lane), as: .superseded, emit: emit)

        var thrown: [ReleasedLane] = []
        var waiting: [(write: Int, law: MotionLaw, completion: Int?, lanes: [Int], numbers: [Int])] = []
        for each in lanes where value.indices.contains(each.lane) {
            held[each.lane] = nil
            value[each.lane] = each.from
            if let sent = deferred.removeValue(forKey: each.lane) {
                destination[each.lane] = sent.destination
                if let group = waiting.firstIndex(where: { $0.write == sent.write }) {
                    waiting[group].lanes.append(each.lane)
                    waiting[group].numbers.append(sent.number)
                } else {
                    waiting.append((sent.write, sent.law, sent.completion, [each.lane], [sent.number]))
                }
            } else {
                destination[each.lane] = each.destination
                thrown.append(each)
            }
        }

        var runs: [(law: MotionLaw, lanes: [ReleasedLane])] = []
        for each in thrown {
            let own = law ?? resting(each.lane) ?? self.law
            if let at = runs.firstIndex(where: { $0.law == own }) { runs[at].lanes.append(each) } else { runs.append((own, [each])) }
        }
        for (index, run) in runs.enumerated() {
            send(
                run.lanes.map(\.lane), at: run.lanes.map(\.velocity), under: run.law, completion: nil, by: .user,
                now: now, reducesMotion: reducesMotion, emit: index == runs.count - 1 ? emit : { _, _, _, _ in })
        }
        for write in waiting {
            let before = numbered
            send(
                write.lanes, at: write.lanes.map { _ in 0 }, under: write.law, completion: write.completion,
                by: .animation, now: now, reducesMotion: reducesMotion, emit: emit)
            // Put there at once, it is over as the hand lets go.
            for (number, lane) in zip(write.numbers, write.lanes) {
                watch(number, [lane], numbered == before ? .ended(.reached) : .goesOn(as: numbered))
            }
        }
    }

    /// The hand loses `lanes` with nothing moved: a program's write of them lands as on any lane, and one that waited is
    /// over as `result`.
    func drop(_ lanes: [Int], as result: HostMotionResult = .superseded) {
        for lane in lanes {
            held[lane] = nil
            if let sent = deferred.removeValue(forKey: lane) { watch(sent.number, [lane], .ended(result)) }
        }
    }

    /// Every lane a hand holds, in order.
    var heldLanes: [Int] { held.keys.sorted() }

    /// The lanes a hand holds that a program's write naming `changed` takes from it: those whose hand does not
    /// wait for it. A stop that names no lane takes every one; one that names lanes takes those alone.
    func interrupted(by changed: UInt64) -> [Int] {
        guard held.values.contains(false) else { return [] }

        let width = value.count
        func names(_ lane: Int) -> Bool { changed & (UInt64(1) << UInt64(min(lane, 63))) != 0 }
        let stopsAll = names((width * 3) + 4) && !(0..<width).contains(where: names)
        return held.keys.sorted().filter { held[$0] == false && (stopsAll || names($0) || names(width + $0)) }
    }
}
