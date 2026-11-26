// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A phase of two axes.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}

/// A state of more numbers than an image's lanes have bits of their own.
private struct Wide: LayoutParameters {
    var numbers = [Double](repeating: 0, count: 32)

    subscript(index: Int) -> Double {
        get { numbers[index] }
        set { numbers[index] = newValue }
    }

    static var axes: [WritableKeyPath<Wide, Double>] { (0..<32).map { \Wide.[$0] } }
}

private struct Normalizer: View {
    @Binding var value: Double

    var body: some View {
        Text("value").onChanged(value) { _, new in
            if new == 1 { value = 2 }
        }
    }
}

/// What the host answers an engine's own write is what that engine has seen, and nothing else is: another's
/// change, the user's hand, a frame put off for an answer still to come.
/// Design: docs/design/core/cycle.md#what-wakes-an-engine
@MainActor
final class EngineEchoTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private func cycle(at time: Double, settling: Bool = false) {
        _ = HostBoundary.cycle(now: time, reducesMotion: false, settling: settling)
    }

    /// Says where the host's channel of `state` stands on the frame at `time`, as `origin`'s.
    private func say<Value: Walked>(
        _ state: State<Value>, _ value: [Double], to destination: [Double], at speed: [Double], time: Double,
        as origin: WriteOrigin = .animation, updating update: HostJourneyUpdate = .position,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        guard let (binding, standing) = HostAnimatorReport.standing(state.number) else {
            return XCTFail("the host carries no journey of that state", file: file, line: line)
        }

        let journey = HostJourney(
            value: value, destination: destination, velocity: speed, motion: standing.motion,
            completion: standing.completion, stopped: standing.stopped)
        XCTAssertTrue(
            HostBoundary.report(journey, updating: update, through: binding, at: time, origin: origin),
            "the report was refused", file: file, line: line)
    }

    // MARK: - The answer to its own write

    /// AN ENGINE THAT SENDS A MOVING STATE ELSEWHERE IS WOKEN BY NEITHER ANSWER: the host says the movement it
    /// ends first and the one it begins after, and both are of that engine's write.
    func testAnEngineThatRetargetsIsWokenByNeitherAnswer() {
        let place = State(wrappedValue: 0.0)
        var (runs, sends) = (0, false)
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(place.projectedValue)
            Text("at").engine(sampling: place.projectedValue) { _, sample in
                runs += 1
                if sends {
                    sends = false
                    place.wrappedValue = sample.destination + 1
                }
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(place, [0], to: [4], at: [2], time: 0)
        cycle(at: 16)
        XCTAssertEqual(runs, 1)

        sends = true
        say(place, [1], to: [4], at: [2], time: 32)
        cycle(at: 32)
        XCTAssertEqual(runs, 2, "it ran on the frame's sample, and wrote")
        say(place, [1], to: [4], at: [2], time: 32, updating: .frame)
        say(place, [1], to: [5], at: [2], time: 32, as: .program)

        XCTAssertFalse(HostBoundary.cyclesAsked, "the answers to its own write asked for a round")
        _ = renders
    }

    /// THE USER'S HAND IS NO ANSWER TO AN ENGINE'S WRITE: said after the write, it wakes the engine that wrote.
    func testTheUsersReportAfterAnEnginesWriteWakesIt() {
        let place = State(wrappedValue: 0.0)
        var sends = false
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(place.projectedValue)
            Text("at").engine(sampling: place.projectedValue) { _, _ in
                if sends {
                    sends = false
                    place.wrappedValue = 1
                }
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(place, [0], to: [0], at: [0], time: 0)
        cycle(at: 16)

        sends = true
        say(place, [0.5], to: [0.5], at: [0], time: 32, as: .user)
        cycle(at: 32)
        say(place, [7], to: [7], at: [0], time: 32, as: .user)

        XCTAssertTrue(HostBoundary.cyclesAsked, "the hand's move was taken for the engine's own echo")
        _ = renders
    }

    /// TWO ENGINES WRITING TWO AXES OF ONE STATE EACH HEAR THE OTHER'S: the answer that carries both is no echo
    /// of either alone.
    func testAnAnswerCarryingAnothersAxisWakesTheEngine() {
        let (orbit, trigger) = (State(wrappedValue: Orbit()), State(wrappedValue: 0.0))
        var turns = false
        let renders = Renders()
        renders.render(VStack {
            Slider(orbit.projectedValue.zoom)
            Text("zoom").engine(following: trigger.projectedValue, priority: 0) { _ in orbit.wrappedValue.zoom = 2 }
            Text("turn").engine(tracking: orbit.projectedValue.journey, priority: 1) { _ in
                if turns {
                    turns = false
                    orbit.wrappedValue.turn = 1
                }
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(orbit, [0, 1], to: [0, 1], at: [0, 0], time: 0)
        cycle(at: 16)

        turns = true
        trigger.wrappedValue = 1
        say(orbit, [0, 1], to: [0, 1], at: [0, 0.5], time: 32, updating: .frame)
        cycle(at: 32)
        say(orbit, [0, 1], to: [1, 2], at: [0, 0], time: 32, as: .program)

        XCTAssertTrue(HostBoundary.cyclesAsked, "the zoom another engine wrote went unseen")
        _ = renders
    }

    /// A HANDLER BEGUN INSIDE AN ENGINE'S RUN WRITES AS A HANDLER: what the host answers its write is no echo of
    /// the engine's.
    func testAHandlerBegunInsideAnEngineWritesAsItself() throws {
        let place = State(wrappedValue: 0.0)
        var clicked: Int?
        let renders = Renders()
        let patch = renders.render(VStack {
            Rectangle().translationX(place.projectedValue)
            Button("go").onClicked { place.wrappedValue = 5 }
            Text("at").engine(sampling: place.projectedValue) { _, _ in
                if let handler = clicked {
                    clicked = nil
                    _ = renders.fire(handler)
                }
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(place, [0], to: [0], at: [0], time: 0)
        cycle(at: 16)

        clicked = try XCTUnwrap(patch.first(.button)?.events?[.clicked])
        say(place, [0.5], to: [0.5], at: [0], time: 32, as: .user)
        cycle(at: 32)
        XCTAssertNil(clicked)
        say(place, [0.5], to: [5], at: [1], time: 32, as: .program)

        XCTAssertTrue(HostBoundary.cyclesAsked, "the handler's write was credited to the engine")
    }

    /// TWO ENGINES EACH SAMPLING AND WRITING ITS OWN AXIS ARE EACH ANSWERED BY THE ONE REPORT OF BOTH: on its own
    /// axis the answer is its own echo, whatever else the report carries.
    func testAnAnswerOfTwoAxesIsEachWritersEchoOnItsOwn() {
        let orbit = State(wrappedValue: Orbit())
        var (turns, zooms) = (false, false)
        let renders = Renders()
        renders.render(VStack {
            Slider(orbit.projectedValue.zoom)
            Text("turn").engine(sampling: orbit.projectedValue.turn, priority: 0) { _, _ in
                if turns {
                    turns = false
                    orbit.wrappedValue.turn += 1
                }
                return .wait
            }
            Text("zoom").engine(sampling: orbit.projectedValue.zoom, priority: 1) { _, _ in
                if zooms {
                    zooms = false
                    orbit.wrappedValue.zoom += 1
                }
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(orbit, [0, 1], to: [0, 1], at: [0, 0], time: 0)
        cycle(at: 16)

        (turns, zooms) = (true, true)
        say(orbit, [0, 1], to: [0, 1], at: [0.5, 0.5], time: 32, updating: .frame)
        cycle(at: 32)
        XCTAssertFalse(turns || zooms, "both ran, and wrote")
        say(orbit, [0, 1], to: [1, 2], at: [0, 0], time: 32, as: .program)

        XCTAssertFalse(HostBoundary.cyclesAsked, "each was woken by the answer to its own axis")
        _ = renders
    }

    /// A WRITE ANOTHER ENGINE MAKES OVER AN ENGINE'S OWN IS NO ECHO OF THE FIRST: the later writer of a number
    /// is the one its next answer is of.
    func testAnAnswerToALaterWritersWriteWakesTheEarlier() {
        let place = State(wrappedValue: 0.0)
        var first = false
        var answered = false
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(place.projectedValue)
            Text("first").engine(sampling: place.projectedValue, priority: 0) { _, _ in
                if first {
                    first = false
                    place.wrappedValue = 1
                }
                return .wait
            }
            Text("second").engine(sampling: place.projectedValue, priority: 1) { _, sample in
                if sample.destination == 1, !answered {
                    answered = true
                    place.wrappedValue = 2
                }
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(place, [0], to: [0], at: [0], time: 0)
        cycle(at: 16)

        first = true
        say(place, [0], to: [0], at: [0.5], time: 32, updating: .frame)
        cycle(at: 32)
        say(place, [0], to: [1], at: [1], time: 32, as: .program)
        cycle(at: 32, settling: true)
        XCTAssertTrue(answered, "the second ran on the answer, and wrote")
        say(place, [0], to: [2], at: [1], time: 32, as: .program)

        XCTAssertTrue(HostBoundary.cyclesAsked, "the first never saw what the second wrote over it")
        _ = renders
    }

    /// A HANDLER WRITING OVER AN ENGINE'S NUMBER WAKES THE ENGINE with the host's answer to the handler.
    func testASamplerSeesTheAnswerToAHandlersWriteOverItsOwn() {
        let level = State(wrappedValue: 0.0)
        var read: [Double] = []
        let renders = Renders()
        renders.render(VStack {
            Normalizer(value: level.projectedValue)
            Text("at").engine(sampling: level.projectedValue) { _, sample in
                read.append(sample.destination)
                if sample.destination == 0 { level.wrappedValue = 1 }
                return .wait
            }
        }.node)
        say(level, [0], to: [0], at: [0], time: 16)
        cycle(at: 16)
        say(level, [1], to: [1], at: [0], time: 16, as: .program)
        renders.revisit(changed: Renderer.shared.pendingChanges)
        XCTAssertEqual(level.wrappedValue, 2, "the handler normalized the engine's write")
        cycle(at: 16, settling: true)
        say(level, [2], to: [2], at: [0], time: 16, as: .program)
        cycle(at: 16, settling: true)

        XCTAssertEqual(read, [0, 2])
    }

    /// THE LANDING OF A MOVEMENT AN ENGINE BEGAN IS A SAMPLE OF A LATER FRAME: said as that frame begins, before
    /// its cycle, it wakes the engine.
    func testTheLandingOnTheNextFrameWakesTheEngineThatBeganIt() {
        let place = State(wrappedValue: 0.0)
        var sends = false
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(place.projectedValue)
            Text("at").engine(sampling: place.projectedValue) { _, _ in
                if sends {
                    sends = false
                    place.wrappedValue = 1
                }
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(place, [0], to: [0], at: [0], time: 0)
        cycle(at: 16)

        sends = true
        say(place, [0], to: [0], at: [0.5], time: 32, updating: .frame)
        cycle(at: 32)
        say(place, [0], to: [1], at: [60], time: 32, as: .program)
        XCTAssertFalse(HostBoundary.cyclesAsked, "the answer of the frame is its echo")

        say(place, [1], to: [1], at: [0], time: 48)
        XCTAssertTrue(HostBoundary.cyclesAsked, "the landing was taken for the echo")
        _ = renders
    }

    /// A WIDE STATE'S ANSWER THAT CARRIES ANOTHER ENGINE'S NUMBER wakes the writer following the whole journey.
    func testAWideStatesAnswerIsNobodysEcho() {
        let (wide, trigger) = (State(wrappedValue: Wide()), State(wrappedValue: 0.0))
        var writes = false
        let renders = Renders()
        renders.render(VStack {
            Text("last").engine(tracking: wide.projectedValue.journey, priority: 0) { _ in
                if writes {
                    writes = false
                    wide.wrappedValue[31] = 1
                }
                return .wait
            }
            Text("first").engine(following: trigger.projectedValue, priority: 1) { _ in wide.wrappedValue[0] = 1 }
        }.node)
        let still = [Double](repeating: 0, count: 32)
        var (moving, there) = (still, still)
        (moving[5], there[0], there[31]) = (0.5, 1, 1)
        cycle(at: 0)
        say(wide, still, to: still, at: still, time: 0)
        cycle(at: 16)

        writes = true
        trigger.wrappedValue = 1
        say(wide, still, to: still, at: moving, time: 32, updating: .frame)
        cycle(at: 32)
        XCTAssertFalse(writes)
        say(wide, still, to: there, at: still, time: 32, as: .program)

        XCTAssertTrue(HostBoundary.cyclesAsked, "the first number, another's, went unseen")
        _ = renders
    }

    /// A WIDE STATE'S OWN LANDING LEAVES ITS WRITER ASLEEP when the written axis has a distinct bit.
    func testAnEngineFollowingAWideJourneySleepsThroughItsOwnLanding() {
        let wide = State(wrappedValue: Wide())
        let still = wide.wrappedValue.numbers
        var runs = 0
        let renders = Renders()
        renders.render(Text("next").engine(tracking: wide.projectedValue.journey) { _ in
            runs += 1
            wide.wrappedValue[0] += 1
            return .wait
        }.motionLaw(.none, for: wide.projectedValue).node)
        say(wide, still, to: still, at: still, time: 16)
        cycle(at: 16)
        for _ in 0..<8 {
            let landed = wide.wrappedValue.numbers
            say(wide, landed, to: landed, at: still, time: 16, as: .program)
            guard HostBoundary.cyclesAsked else { break }
            cycle(at: 16, settling: true)
        }

        XCTAssertEqual(runs, 1)
        XCTAssertEqual(wide.wrappedValue[0], 1)
        _ = renders
    }

    // MARK: - A run put off

    /// A WRITE OF A DISTINCT NUMBER IN A WIDE STATE LEAVES ITS OTHER SAMPLERS FREE TO RUN on the frame.
    func testASamplerOfAWideStateRunsWhileADifferentAxisAwaitsItsAnswer() {
        let (wide, trigger) = (State(wrappedValue: Wide()), State(wrappedValue: 0.0))
        let still = wide.wrappedValue.numbers
        var read: [Double] = []
        let renders = Renders()
        renders.render(VStack {
            Text("write").engine(following: trigger.projectedValue, priority: 0) { _ in
                if trigger.wrappedValue != 0 { wide.wrappedValue[30] = trigger.wrappedValue }
            }
            Text("read").engine(sampling: wide.projectedValue[dynamicMember: \Wide.[0]], priority: 1) { _, sample in
                read.append(sample.value)
                return .again
            }
        }.node)
        say(wide, still, to: still, at: still, time: 16)
        cycle(at: 16)
        XCTAssertEqual(read, [0], "the sampler receives the owner's first report")
        trigger.wrappedValue = 1
        cycle(at: 32)

        XCTAssertEqual(wide.wrappedValue[30], 1)
        XCTAssertEqual(read, [0, 0])
        _ = renders
    }

    /// THE FIRST FRAME AFTER A STALL RUNS A DEFERRED SAMPLER ON ITS ANSWER and gives it a fresh clock.
    func testASamplerPutOffAfterASilenceRunsOnTheAnswerOfThatFrame() {
        let (level, trigger) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var read: [Double] = []
        var elapsed: [Double] = []
        let renders = Renders()
        renders.render(VStack {
            Text("write").engine(following: trigger.projectedValue, priority: 0) { _ in
                level.wrappedValue = trigger.wrappedValue
            }
            Text("sample").engine(sampling: level.projectedValue, priority: 1) { cycle, sample in
                read.append(sample.destination)
                elapsed.append(cycle.elapsedSeconds)
                return .again
            }
        }.node)
        say(level, [0], to: [0], at: [0], time: 16)
        cycle(at: 16)
        trigger.wrappedValue = 1
        cycle(at: 200)
        XCTAssertEqual(read, [0], "the sampler waits for the host")
        say(level, [0], to: [1], at: [1], time: 200, as: .program)
        cycle(at: 200, settling: true)

        XCTAssertEqual(read, [0, 1])
        XCTAssertEqual(elapsed, [0, 0])
        _ = renders
    }

    /// A SAMPLER GOING ON OF ITS OWN GOES ON PAST A WAY BACK REFUSED: the write taken back leaves nothing awaited.
    func testASamplerGoesOnPastAWayBackRefused() {
        let (level, trigger) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        let rounded = level.projectedValue.convert({ $0.rounded() }, back: { $0 })
        var runs = 0
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(level.projectedValue)
            Rectangle().translationY(rounded)
            Text("writer").engine(following: trigger.projectedValue, priority: 0) { _ in rounded.wrappedValue = 0.5 }
            Text("at").engine(sampling: level.projectedValue, priority: 1) { _, _ in
                runs += 1
                return .again
            }
        }.node)
        cycle(at: 0)
        say(level, [0], to: [0], at: [0], time: 0)
        cycle(at: 16)
        XCTAssertEqual(runs, 1)

        trigger.wrappedValue = 1
        cycle(at: 32)
        cycle(at: 48)
        XCTAssertEqual(runs, 3, "the sampler stopped at the refused write")
        XCTAssertEqual(level.wrappedValue, 0)
        _ = renders
    }

    /// A SAMPLER OF ONE AXIS IS NOT PUT OFF FOR ANOTHER'S WRITE, and goes on of its own.
    func testASamplerOfOneAxisGoesOnPastAnothersWrite() {
        let (orbit, trigger) = (State(wrappedValue: Orbit()), State(wrappedValue: 0.0))
        var runs = 0
        let renders = Renders()
        renders.render(VStack {
            Slider(orbit.projectedValue.turn)
            Text("turn").engine(following: trigger.projectedValue, priority: 0) { _ in orbit.wrappedValue.turn += 1 }
            Text("zoom").engine(sampling: orbit.projectedValue.zoom, priority: 1) { _, _ in
                runs += 1
                return .again
            }
        }.node)
        cycle(at: 0)
        say(orbit, [0, 1], to: [0, 1], at: [0, 0], time: 0)
        cycle(at: 16)
        XCTAssertEqual(runs, 1)

        trigger.wrappedValue = 1
        cycle(at: 32)
        cycle(at: 48)
        XCTAssertEqual(runs, 3, "the turn's write stopped the zoom's sampler")
        _ = renders
    }

    /// A RUN PUT OFF FOR AN ANSWER IS TOLD THE TIME SINCE IT LAST RAN, and is handed the answer.
    func testARunPutOffIsToldTheTimeItMissed() {
        let (level, trigger) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var seen: [(elapsed: Double, destination: Double)] = []
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(level.projectedValue)
            Text("writer").engine(following: trigger.projectedValue, priority: 0) { _ in level.wrappedValue = 1 }
            Text("at").engine(sampling: level.projectedValue, priority: 1) { cycle, level in
                seen.append((cycle.elapsedSeconds * 1000, level.destination))
                return .again
            }
        }.node)
        cycle(at: 0)
        say(level, [0], to: [0], at: [0], time: 0)
        cycle(at: 16)

        trigger.wrappedValue = 1
        cycle(at: 32)
        XCTAssertEqual(seen.count, 1, "it ran before the host answered the write")
        say(level, [0], to: [1], at: [1], time: 32, as: .program)
        cycle(at: 32, settling: true)

        XCTAssertEqual(seen.count, 2)
        XCTAssertEqual(seen.last?.destination, 1, "handed the answer")
        XCTAssertEqual(seen.last?.elapsed ?? 0, 16, accuracy: 1e-9, "told the time since it last ran")
        _ = renders
    }

    /// A STATE PUT WHERE IT WAS GOING IS AWAITED TOO: the sampler that follows is handed where it landed, never
    /// the frame before with the landing still to come.
    func testAStatePutWhereItWasGoingIsAwaited() {
        let (place, trigger) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var read: [Double] = []
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(place.projectedValue)
            Text("lander").engine(following: trigger.projectedValue, priority: 0) { _ in
                place.projectedValue.journey.snap(to: 10)
            }
            Text("at").engine(sampling: place.projectedValue, priority: 1) { _, place in
                read.append(place.value)
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(place, [0], to: [0], at: [0], time: 0)
        place.wrappedValue = 10
        cycle(at: 16)
        read.removeAll()

        trigger.wrappedValue = 1
        say(place, [3], to: [10], at: [5], time: 32, updating: .frame)
        cycle(at: 32)
        say(place, [10], to: [10], at: [0], time: 32, as: .program)
        cycle(at: 32, settling: true)

        XCTAssertEqual(read, [10], "one sample of the frame, where it landed")
        _ = renders
    }

    // MARK: - One clock, and what a sampler consumes

    /// A SAMPLE READ INSIDE THE RUN AND THE ONE HANDED TO IT ARE OF ONE INSTANT, the run's own.
    func testASampleReadInsideTheRunIsOfTheRunsInstant() throws {
        let level = State(wrappedValue: 0.0)
        var seen: [(handed: Duration, read: Duration?, cycle: Double)] = []
        let renders = Renders()
        renders.render(Text("at").engine(sampling: level.projectedValue) { cycle, sample in
            seen.append((sample.time, level.projectedValue.journey.sample?.time, cycle.nowSeconds * 1000))
            return .wait
        }.node)
        cycle(at: 0)
        say(level, [1], to: [9], at: [1], time: 100)
        cycle(at: 100)
        _ = HostBoundary.frameApplied(at: 105)
        say(level, [2], to: [9], at: [1], time: 104)
        cycle(at: 104)

        let last = try XCTUnwrap(seen.last)
        XCTAssertEqual(last.read, last.handed, "two times in one run")
        XCTAssertEqual(last.handed, .microseconds(Int64((last.cycle * 1000).rounded())), "and the run's own")
        _ = renders
    }

    /// WHAT THE HOST SAYS WHILE A RUN IS UNDER WAY IS OF THE RUN'S INSTANT: a report made inside it moves no
    /// clock, so a sample read after it is of the time the run was handed.
    func testAReportMadeInsideARunMovesNoClock() throws {
        let (level, other) = (State(wrappedValue: 0.0), State(wrappedValue: 0.0))
        var seen: [(handed: Duration, read: Duration?)] = []
        var inside: (() -> Void)?
        let renders = Renders()
        renders.render(VStack {
            Rectangle().translationX(other.projectedValue)
            Text("at").engine(sampling: level.projectedValue) { _, sample in
                inside?()
                seen.append((sample.time, level.projectedValue.journey.sample?.time))
                return .wait
            }
        }.node)
        cycle(at: 0)
        say(level, [1], to: [9], at: [1], time: 100)
        say(other, [0], to: [0], at: [0], time: 100)
        cycle(at: 100)

        let (binding, standing) = try XCTUnwrap(HostAnimatorReport.standing(other.number))
        inside = {
            let moved = HostJourney(
                value: [3], destination: standing.destination, velocity: [1], motion: standing.motion,
                completion: standing.completion, stopped: standing.stopped)
            _ = HostBoundary.report(moved, updating: .frame, through: binding, at: 105, origin: .animation)
        }
        say(level, [2], to: [9], at: [1], time: 104)
        cycle(at: 104)

        let last = try XCTUnwrap(seen.last)
        XCTAssertEqual(last.read, last.handed, "the report inside the run split its clock")
        _ = renders
    }

    /// A CONVERSION MADE WHERE THE ENGINE IS DECLARED IS KEPT BY THE ENGINE: no name holds its result, and it
    /// follows its source all the same.
    func testAConversionMadeInTheDeclarationFollowsItsSource() throws {
        let source = State(wrappedValue: 2.0)
        var image: () -> HostStorage? = { nil }
        func page() -> Node {
            let doubled = source.projectedValue.convert { $0 * 2 }
            image = { [weak storage = doubled.storage] in storage?.image }
            return Text("at").engine(sampling: doubled) { _, _ in .wait }.node
        }
        let renders = Renders()
        renders.render(page())
        cycle(at: 0)
        let number = try XCTUnwrap(image()?.number, "nothing keeps the conversion's result")
        XCTAssertEqual(try XCTUnwrap(HostAnimatorReport.standing(number)).journey.destination, [4])

        source.wrappedValue = 3
        cycle(at: 16)
        XCTAssertEqual(
            try XCTUnwrap(HostAnimatorReport.standing(number)).journey.destination, [6],
            "the source's write never reached the derived state")
        _ = renders
    }
}
