// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// An engine sampling states: handed each state's sample of one frame as its arguments, once every one has a
/// sample, and again when one changes.
/// Design: docs/design/core/journeys.md#an-engines-samples
@MainActor
final class EngineSamplingTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    private func cycle(at time: Double) {
        Renderer.shared.board.cycle(now: time, reducesMotion: false)
    }

    /// Reports where the host's channel of `state` stands on the frame at `time`.
    private func report<Value: Walked>(
        _ state: State<Value>, value: [Double], destination: [Double], velocity: [Double], at time: Double,
        file: StaticString = #filePath, line: UInt = #line
    ) {
        guard let (binding, standing) = HostAnimatorReport.standing(state.number) else {
            return XCTFail("the host carries no journey of that state", file: file, line: line)
        }

        let lanes = HostChannelLanes(
            value: value, destination: destination, velocity: velocity, motion: standing.motion,
            completion: standing.completion, stopped: standing.stopped)
        XCTAssertTrue(
            HostBoundary.report(lanes, updating: .position, through: binding, at: time), "the report was refused",
            file: file, line: line)
    }

    /// THE SAMPLES ARE THE ARGUMENTS, OF ONE FRAME, ONCE EVERY STATE NAMED HAS ONE: with one state's channel
    /// silent the engine is not run; with both said it is handed both, each in its own type, a speed in the
    /// value's `Velocity`, and the one standing still carries the time of the frame the other moved on.
    func testTheSamplesAreTheArgumentsOfOneFrame() throws {
        let (level, place) = (State(wrappedValue: 0.0), State(wrappedValue: Point(x: 0, y: 0)))
        var read: [(level: MotionSample<Double>, place: MotionSample<Point>)] = []
        let renders = Renders()
        renders.render(
            Text("at").engine(sampling: level.projectedValue, place.projectedValue) { _, level, place in
                read.append((level, place))
                return .wait
            }.node)
        cycle(at: 0)
        XCTAssertTrue(read.isEmpty, "no state has a sample yet")

        report(level, value: [3], destination: [9], velocity: [-2], at: 16)
        cycle(at: 16)
        XCTAssertTrue(read.isEmpty, "one state's channel has said nothing")

        report(place, value: [5, 6], destination: [5, 6], velocity: [0, 0], at: 32)
        cycle(at: 32)
        report(level, value: [4], destination: [9], velocity: [-1.5], at: 48)
        cycle(at: 48)

        XCTAssertEqual(read.count, 2, "once with its first whole set, once for the changed sample")
        let last = try XCTUnwrap(read.last)
        XCTAssertEqual(
            last.level, MotionSample(value: 4, destination: 9, velocity: -1.5, time: .milliseconds(48)))
        XCTAssertEqual(
            last.place,
            MotionSample(
                value: Point(x: 5, y: 6), destination: Point(x: 5, y: 6), velocity: Point(x: 0, y: 0),
                time: .milliseconds(48)),
            "the one standing still is of the frame the run reads on")
        _ = renders
    }

    /// A FIELD THAT IS AN AXIS IS SAMPLED ON ITS STATE'S CHANNEL, BY ITS OWN LANE: nothing is said, the engine is
    /// a consumer of the whole state's channel, and it is run by its own number alone - not by another axis
    /// moving, not by the same sample at a later time, and by a speed changing with nothing else.
    func testAFieldThatIsAnAxisIsSampledByItsOwnLane() throws {
        let orbit = State(wrappedValue: Orbit())
        var read: [MotionSample<Double>] = []
        let renders = Renders()
        renders.render(Text("at").engine(sampling: orbit.projectedValue.zoom) { _, zoom in
            read.append(zoom)
            return .wait
        }.node)
        cycle(at: 0)
        XCTAssertFalse(hasComplained("no journey of its own"), "an axis sampled is no journey asked for")
        XCTAssertEqual(orbit.projectedValue.storage.carryWalked()?.consumers, 1, "a consumer of its state's channel")

        report(orbit, value: [0, 1], destination: [0, 2], velocity: [0, 4], at: 16)
        cycle(at: 16)
        XCTAssertEqual(read, [MotionSample(value: 1, destination: 2, velocity: 4, time: .milliseconds(16))])

        report(orbit, value: [0.5, 1], destination: [3, 2], velocity: [9, 4], at: 32)
        cycle(at: 32)
        XCTAssertEqual(read.count, 1, "another axis moved alone")

        report(orbit, value: [0.5, 1], destination: [3, 2], velocity: [9, 4], at: 48)
        cycle(at: 48)
        XCTAssertEqual(read.count, 1, "the same sample at a later time")

        report(orbit, value: [0.5, 1], destination: [3, 2], velocity: [9, 2.5], at: 64)
        cycle(at: 64)
        XCTAssertEqual(read.last, MotionSample(value: 1, destination: 2, velocity: 2.5, time: .milliseconds(64)))
        XCTAssertEqual(read.count, 2, "its speed alone is a changed sample")
        _ = renders
    }

    /// TIME ALONE WAKES IT NOT, A SPEED ALONE DOES: a whole state's engine is not run by the same sample said
    /// again later, and is run where nothing but the speed changed.
    func testTimeAloneWakesItNotAndASpeedAloneDoes() {
        let level = State(wrappedValue: 0.0)
        var speeds: [Double] = []
        let renders = Renders()
        renders.render(Text("at").engine(sampling: level.projectedValue) { _, level in
            speeds.append(level.velocity)
            return .wait
        }.node)
        cycle(at: 0)

        report(level, value: [3], destination: [9], velocity: [-2], at: 16)
        cycle(at: 16)
        report(level, value: [3], destination: [9], velocity: [-2], at: 32)
        cycle(at: 32)
        cycle(at: 48)
        XCTAssertEqual(speeds, [-2], "the same sample at a later time is no reason")

        report(level, value: [3], destination: [9], velocity: [-7], at: 64)
        cycle(at: 64)
        XCTAssertEqual(speeds, [-2, -7], "an arithmetic of the speed alone is run by it")
        _ = renders
    }

    /// A STATE THE HOST WRITES ITSELF HAS NO CHANNEL, AND AN ENGINE HANDED ONE IS SAID: it would wait for a sample
    /// that never comes.
    func testAnEngineHandedAStateWithNoChannelIsSaid() {
        let room = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))
        var ran = 0
        let renders = Renders()
        renders.render(Caliper().measured(into: room.projectedValue).engine(sampling: room.projectedValue) { _, _ in
            ran += 1
            return .wait
        }.node)
        cycle(at: 0)
        moved(room.number, to: [0, 0, 3, 3])
        cycle(at: 16)

        XCTAssertEqual(ran, 0, "no sample of a feed ever comes")
        XCTAssertTrue(hasComplained("An engine was handed a state that has no channel"))
        _ = renders
    }

    /// A CONVERSION'S RESULT IS A STATE WITH A CHANNEL OF ITS OWN: an engine sampling it is its consumer and is
    /// handed where it stands.
    func testAConversionsResultIsSampled() throws {
        let source = State(wrappedValue: 2.0)
        let doubled = source.projectedValue.convert { $0 * 2 }
        var read: [Double] = []
        let renders = Renders()
        renders.render(Text("at").engine(sampling: doubled) { _, doubled in
            read.append(doubled.value)
            return .wait
        }.node)
        cycle(at: 0)

        let image = try XCTUnwrap(doubled.storage.carryWalked())
        XCTAssertEqual(image.consumers, 1)
        let number = try XCTUnwrap(image.number)
        let (binding, standing) = try XCTUnwrap(HostAnimatorReport.standing(number))
        XCTAssertEqual(standing.destination, [4], "the derived destination")
        XCTAssertTrue(HostBoundary.report(standing, updating: .position, through: binding, at: 16))
        cycle(at: 16)

        XCTAssertEqual(read, [4])
        XCTAssertFalse(hasComplained("has no channel"))
        _ = renders
    }

    /// A SAMPLE'S TIME IS ITS RUN'S: though a reading taken since moved the board's latest frame on, the sample an
    /// engine is handed carries the instant its cycle is told.
    func testASamplesTimeIsItsCyclesOwn() throws {
        let level = State(wrappedValue: 0.0)
        var seen: [(sample: Duration, cycle: Double)] = []
        let renders = Renders()
        renders.render(Text("at").engine(sampling: level.projectedValue) { cycle, level in
            seen.append((level.time, cycle.now))
            return .wait
        }.node)
        cycle(at: 0)
        report(level, value: [1], destination: [9], velocity: [1], at: 100)
        cycle(at: 100)
        _ = HostBoundary.frameApplied(at: 105)
        report(level, value: [2], destination: [9], velocity: [1], at: 104)
        cycle(at: 104)

        let last = try XCTUnwrap(seen.last)
        XCTAssertEqual(last.sample, .microseconds(Int64(last.cycle * 1000)), "the sample is of the cycle it is handed in")
        _ = renders
    }

    /// A SAMPLER THE ONLY CONSUMER OF A CONVERSION FOLLOWS ITS SOURCE: with no view wearing the derived state and
    /// no body reading it, a write of the source is worked out into the derived destination the host is handed.
    func testASamplerAloneOnAConversionFollowsItsSource() throws {
        let source = State(wrappedValue: 2.0)
        let doubled = source.projectedValue.convert { $0 * 2 }
        let renders = Renders()
        renders.render(Text("at").engine(sampling: doubled) { _, _ in .wait }.node)
        cycle(at: 0)
        let number = try XCTUnwrap(doubled.storage.carryWalked()?.number)
        XCTAssertEqual(try XCTUnwrap(HostAnimatorReport.standing(number)).lanes.destination, [4])

        source.wrappedValue = 3
        cycle(at: 16)
        XCTAssertEqual(
            try XCTUnwrap(HostAnimatorReport.standing(number)).lanes.destination, [6],
            "the source's write never reached the derived state")
        _ = renders
    }

    /// A STATE A CONTROL READS AS A DISCRETE NUMBER AND AN ENGINE SAMPLES SHARE NOTHING BUT THE STATE, WHICHEVER
    /// MOUNTED FIRST: the control is handed the destination, the engine the channel's sample.
    func testADiscreteReceiverAndASamplingEngineStandInEitherOrder() throws {
        for engineFirst in [false, true] {
            Renderer.shared.clearInvalidation()
            Renderer.shared.clearStates()
            let limit = State(wrappedValue: 0.2)
            let binding = limit.projectedValue
            var read: [MotionSample<Double>] = []
            let slider = { Slider(0.5).maximum(binding).id("limit").node }
            let engine = {
                Text("at").engine(sampling: binding) { _, limit in
                    read.append(limit)
                    return .wait
                }.id("engine").node
            }
            let renders = Renders()
            renders.render(stack([engineFirst ? engine() : slider()], id: "root"))
            cycle(at: 0)
            renders.render(stack(engineFirst ? [engine(), slider()] : [slider(), engine()], id: "root"))
            cycle(at: 16)

            let image = try XCTUnwrap(binding.storage.carryWalked(), "the engine's channel, engine first: \(engineFirst)")
            XCTAssertEqual(image.consumers, 1, "the engine alone consumes the channel")
            report(limit, value: [0.2], destination: [0.2], velocity: [0], at: 32)
            cycle(at: 32)
            XCTAssertEqual(read.last?.value, 0.2, "engine first: \(engineFirst)")

            limit.wrappedValue = 0.9
            cycle(at: 48)
            let plain = try XCTUnwrap(binding.image?.number.flatMap(Renderer.shared.board.whole))
            XCTAssertEqual(StateImage.lane(0, of: plain), 0.9, "the control is handed where the state is going")
            XCTAssertEqual(read.last?.value, 0.2, "the engine where the channel stands, engine first: \(engineFirst)")
            _ = renders
        }
    }

    /// WHERE A THROW REACHES IS WORKED OUT OF THE SAMPLE ALONE, so of one kept after its view left: a law's answer
    /// by the speed as it was, the value itself under `.none`, and nothing for `.inherited`, which names no law.
    func testASampleKeptSaysWhereAThrowReaches() throws {
        let tint = State(wrappedValue: Color(red: 204, green: 128, blue: 128))
        var kept: MotionSample<Color>?
        let renders = Renders()
        renders.render(stack([Text("at").engine(sampling: tint.projectedValue) { _, tint in
            kept = tint
            return .wait
        }.node], id: "root"))
        cycle(at: 0)
        report(tint, value: [0.8, 0.5, 0.5, 1], destination: [0, 0, 0, 1], velocity: [-2, 0.5, 0, 0], at: 16)
        cycle(at: 16)
        renders.render(stack([], id: "root"))

        let sample = try XCTUnwrap(kept)
        XCTAssertEqual(sample.velocity, [-2, 0.5, 0, 0], "four signed numbers, as the host said them")
        let law = MotionLaw.eased(.milliseconds(300), curve: .linear)
        guard case .lanes(let reached)? = sample.reach(law)?.carried else { return XCTFail("a color lies as lanes") }
        XCTAssertEqual(reached[0], 0.8 + HostMotionLaw.carried(-2, under: law), accuracy: 0.003, "the red fell on")
        XCTAssertEqual(reached[1], 0.5 + HostMotionLaw.carried(0.5, under: law), accuracy: 0.003, "the green rose")
        XCTAssertEqual(sample.reach(.none), sample.value, "no law carries it on")
        XCTAssertNil(sample.reach(.inherited), "a sample knows no law of its state's")
    }
}

/// A layout's parameters of two axes.
private struct Orbit: LayoutParameters {
    var turn = 0.0
    var zoom = 1.0

    static var axes: [WritableKeyPath<Orbit, Double>] { [\.turn, \.zoom] }
}
