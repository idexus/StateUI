// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// The engine that animates a state: a state's animator is the one `engine(animating:)` mounted for it, a token
// good for one call, a movement that ends when the engine says so and is answered once the host has shown the frame.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class EngineMotionTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// AN ENGINE ANIMATES ITS STATE TO WHERE IT IS SENT: frame by frame it says where the value stands, the host is
    /// handed each frame at once, and the movement is answered `.reached(.animated)` as the engine finishes - by
    /// the host, once it has the frame.
    func testAnEngineAnimatesItsStateAndTheMovementEndsWhenItFinishes() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(Dot(handle: handle).node)
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)

        let run = try XCTUnwrap(offset.motionChannel).move(to: 120)
        XCTAssertNil(run.resultSoFar, "handed to the engine, it waits for the engine's word")
        XCTAssertEqual(offset.wrappedValue, 120, "the destination is the state's at once")

        var answered: [HostFinishedMotion] = []
        var samples: [Double] = []
        for frame in 1...200 where run.resultSoFar == nil {
            answered += cycle(at: Double(frame) * 16)
            if let sample = offset.channelSample { samples.append(sample.value) }
            let crossed = try XCTUnwrap(offset.storage.channelImage()?.number.flatMap(Renderer.shared.board.whole))
            XCTAssertEqual(
                ImageBytes.lane(0, of: crossed), ImageBytes.lane(1, of: crossed),
                "the host is handed the engine's frame as where the value is going")
            if !answered.isEmpty { answered.forEach { HostBoundary.complete($0.completion, as: $0.result) } }
        }

        XCTAssertEqual(run.resultSoFar, .reached(.animated))
        XCTAssertEqual(answered.count, 1, "answered once")
        XCTAssertTrue(samples.contains { $0 > 0 && $0 < 120 }, "the frames between were the channel's samples")
        XCTAssertEqual(offset.channelSample?.value, 120)
        XCTAssertEqual(offset.channelSample?.velocity, 0)
        _ = renders
    }

    /// A NEWER DESTINATION SUPERSEDES; A STOP STOPS; THE ENGINE GONE DETACHES: each movement handed over hears one
    /// word.
    func testAMovementHandedToTheEngineEndsOnce() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Dot(handle: handle).node], id: "root"))
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)

        let first = try XCTUnwrap(offset.motionChannel).move(to: 100)
        let second = try XCTUnwrap(offset.motionChannel).move(to: 50)
        XCTAssertEqual(first.resultSoFar, .superseded, "a newer destination took it")

        cycle(at: 16)
        try XCTUnwrap(offset.motionChannel).stop()
        XCTAssertEqual(second.resultSoFar, .stopped)
        let stood = try XCTUnwrap(offset.channelSample).value
        let ran = handle.ran
        for frame in 2...8 { cycle(at: Double(frame) * 16) }
        let lanes = try XCTUnwrap(offset.storage.channelLanes)
        XCTAssertEqual([lanes.value, lanes.destination, offset.wrappedValue], [stood, stood, stood], "where it stood")
        XCTAssertEqual(lanes.velocity, ChannelLanes<Double>.still, "still")
        XCTAssertEqual(handle.ran, ran, "the engine idles until the state is written again")

        let third = try XCTUnwrap(offset.motionChannel).move(to: 10)
        offset.wrappedValue = 20
        XCTAssertEqual(third.resultSoFar, .superseded, "a plain write is a newer destination too")

        let fourth = try XCTUnwrap(offset.motionChannel).move(to: 30)
        renders.render(stack([], id: "root"))
        XCTAssertEqual(fourth.resultSoFar, .detached, "its animator and its last consumer left")
    }

    /// A STOP AN ENGINE'S STATE REFUSES THROWS, AND THE MOVEMENT GOES ON: the value the engine stands at is the
    /// state's first, as a stop of the host's movement takes it.
    func testAStopAnEnginesStateRefusesThrowsAndTheMovementGoesOn() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Dot(handle: handle).node], id: "root"))
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)
        let run = try XCTUnwrap(offset.motionChannel).move(to: 50)
        cycle(at: 16)
        offset.storage.refuses = { _ in "the dot will not stand between" }

        XCTAssertThrowsError(try XCTUnwrap(offset.motionChannel).stop())
        XCTAssertNil(run.resultSoFar, "the movement goes on")
        XCTAssertEqual(offset.wrappedValue, 50)
        _ = renders
    }

    /// TWO PUTS IN ONE TURN: THE FIRST IS SUPERSEDED, its value never shown; the second is answered with the frame.
    func testTheFirstOfTwoPutsInOneTurnIsSuperseded() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Dot(handle: handle).node], id: "root"))
        let channel = try XCTUnwrap(handle.offset?.motionChannel)
        cycle(at: 0)

        let first = try channel.move(to: 10, .none)
        let second = try channel.move(to: 20, .none)
        XCTAssertEqual(first.resultSoFar, .superseded, "a newer destination took it before any frame showed it")

        for finished in cycle(at: 16) { HostBoundary.complete(finished.completion, as: finished.result) }
        XCTAssertEqual(first.resultSoFar, .superseded)
        XCTAssertEqual(second.resultSoFar, .reached(.immediate(.motionDisabled)))
        _ = renders
    }

    /// A STOP AFTER A PUT IN ONE TURN STOPS NOTHING: the state stands where it was put, and the put is answered with
    /// the frame that shows it there.
    func testAStopAfterAPutInOneTurnStopsNothing() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Dot(handle: handle).node], id: "root"))
        let channel = try XCTUnwrap(handle.offset?.motionChannel)
        cycle(at: 0)

        let put = try channel.move(to: 10, .none)
        try channel.stop()
        XCTAssertNil(put.resultSoFar, "the stop took the put back")

        for finished in cycle(at: 16) { HostBoundary.complete(finished.completion, as: finished.result) }
        XCTAssertEqual(put.resultSoFar, .reached(.immediate(.motionDisabled)))
        _ = renders
    }

    /// A STOP ANSWERS A MOVEMENT THE ENGINE LEFT OPEN AT ITS DESTINATION: stopped, and nothing written.
    func testAStopAnswersAMovementTheEngineLeftOpen() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Settling(handle: handle).node], id: "root"))
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)
        let run = try XCTUnwrap(offset.motionChannel).move(to: 50)
        cycle(at: 16)
        XCTAssertNil(run.resultSoFar, "the engine stands there and finished nothing")
        let stamp = offset.storage.stamp

        try XCTUnwrap(offset.motionChannel).stop()

        XCTAssertEqual(run.resultSoFar, .stopped)
        XCTAssertEqual(offset.storage.stamp, stamp, "nothing written")
        _ = renders
    }

    /// A STOP OF THE WHOLE AT REST IDLES AN ENGINE THAT GOES ON ASKING: the movement it left open is stopped and the
    /// engine is asked no more until the state is written again.
    func testAStopAtRestIdlesAnEngineThatGoesOnAsking() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Settling(handle: handle, again: true).node], id: "root"))
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)
        let run = try XCTUnwrap(offset.motionChannel).move(to: 50)
        cycle(at: 16)
        cycle(at: 32)

        try XCTUnwrap(offset.motionChannel).stop()
        let ran = handle.ran
        cycle(at: 48)
        cycle(at: 64)

        XCTAssertEqual(run.resultSoFar, .stopped)
        XCTAssertEqual(handle.ran, ran, "the engine idles")
        _ = renders
    }

    /// A STOP OF A NUMBER AT REST STOPS NOTHING OF THE ENGINE'S MOVEMENT: it moves x, and a stop of the still y
    /// leaves it going to its end.
    func testAStopOfANumberAtRestLeavesTheEnginesMovementGoing() throws {
        let handle = DuoHandle()
        let renders = Renders()
        renders.render(stack([Drifter(handle: handle).node], id: "root"))
        let duo = try XCTUnwrap(handle.duo)
        cycle(at: 0)
        let run = try XCTUnwrap(duo.motionChannel).move(to: Duo(x: 40, y: 0))
        cycle(at: 16)

        try XCTUnwrap(duo.y.motionChannel).stop()
        XCTAssertNil(run.resultSoFar, "the movement goes on")
        for frame in 2...10 {
            for finished in cycle(at: Double(frame) * 16) { HostBoundary.complete(finished.completion, as: finished.result) }
        }
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
        _ = renders
    }

    /// A STOPPED ENGINE'S STATE IS SAMPLED WHERE IT STOOD: an engine sampling it reads the stop - there, going
    /// nowhere, still.
    func testAStoppedEnginesStateIsSampledWhereItStood() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Dot(handle: handle, sampled: true).node], id: "root"))
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)
        _ = try XCTUnwrap(offset.motionChannel).move(to: 50)
        cycle(at: 16)
        cycle(at: 32)

        try XCTUnwrap(offset.motionChannel).stop()
        let stood = offset.wrappedValue
        cycle(at: 48)

        let read = try XCTUnwrap(handle.read.last)
        XCTAssertEqual(read.value, stood, accuracy: 0.000_1)
        XCTAssertEqual(read.destination, stood, accuracy: 0.000_1)
        XCTAssertEqual(read.velocity, 0)
        _ = renders
    }

    /// A PUT ITS LAST CONSUMER LEAVES BEFORE ANY FRAME IS DETACHED: nothing showed it there.
    func testAPutWhoseLastConsumerLeavesBeforeAFrameIsDetached() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Dot(handle: handle).node], id: "root"))
        let channel = try XCTUnwrap(handle.offset?.motionChannel)
        cycle(at: 0)

        let put = try channel.move(to: 10, .none)
        renders.render(stack([], id: "root"))
        for finished in cycle(at: 16) { HostBoundary.complete(finished.completion, as: finished.result) }

        XCTAssertEqual(put.resultSoFar, .detached)
    }

    /// A FINISHED TOKEN KEPT PAST ITS CALL WRITES NOTHING AND IS SAID NOTHING OF: only an update in the frame it
    /// finished is said.
    func testAFinishedTokenKeptPastItsCallIsSaidNothing() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Keeping(handle: handle).node], id: "root"))
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)
        _ = try XCTUnwrap(offset.motionChannel).move(to: 50)
        cycle(at: 16)
        XCTAssertNil(offset.storage.animatingEngine?.finished, "the call that finished is over: nothing is said of it")

        try XCTUnwrap(handle.kept).update(value: 7, velocity: 0)
        XCTAssertEqual(offset.storage.channelLanes?.value, 50, "nothing written")
        _ = renders
    }

    /// A FINISHED MOVEMENT TAKES NO UPDATE IN ITS FRAME: what is answered reached is what the frame shows.
    func testAFinishedMovementTakesNoUpdateInItsFrame() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(stack([Overshooting(handle: handle).node], id: "root"))
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)

        _ = try XCTUnwrap(offset.motionChannel).move(to: 50)
        cycle(at: 16)

        XCTAssertEqual(offset.storage.channelLanes?.value, 50, "the frame shows where it was answered reached")
        _ = renders
    }

    /// AN ENGINE THAT BECOMES AN ANIMATOR ON A KEPT VIEW RUNS AS ONE: before every other engine of the frame.
    func testAnEngineThatBecomesAnAnimatorOnAKeptViewRunsFirst() throws {
        let ball = State(wrappedValue: 0.0), ticking = State(wrappedValue: 0)
        var ran: [String] = []
        let renders = Renders()
        func tree(_ animates: Bool) -> Node {
            let other = Rectangle().engine(tracking: ticking.projectedValue) { _ in
                ran.append("other")
                return .again
            }
            let dot = Rectangle().translationX(ball.projectedValue)
            return stack([
                other.id("other").node,
                (animates
                    ? dot.engine(animating: ball.projectedValue) { _, motion in
                        ran.append("animator")
                        motion.update(value: motion.value + 1, velocity: 60)
                        return .again
                    }
                    : dot.engine(tracking: ticking.projectedValue) { _ in .again }).id("dot").node,
            ], id: "root")
        }

        renders.render(tree(false))
        cycle(at: 0)
        renders.render(tree(true))
        _ = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 100)
        ran = []
        cycle(at: 16)

        XCTAssertEqual(ran, ["animator", "other"], "an animator runs before every other engine of the frame")
    }

    /// AN ENGINE'S STATE TAKES NO MOTION: a move naming one is refused before anything is written.
    func testAnEnginesStateTakesNoMotion() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(Dot(handle: handle).node)
        let offset = try XCTUnwrap(handle.offset)

        XCTAssertEqual(try XCTUnwrap(offset.motionChannel).move(to: 40, .spring()).resultSoFar, .notStarted(.incompatibleAnimator))
        XCTAssertEqual(offset.wrappedValue, 0, "nothing was written")
        _ = renders
    }

    /// WITH NO ANIMATOR MOUNTED A STATE IS THE HOST'S TO MOVE: nothing about the state says an engine, so a
    /// movement of it is the host's - handed its destination under the state's law, not put there.
    func testWithNoAnimatorTheHostMovesTheState() throws {
        let ball = State(wrappedValue: 0.0)
        let renders = Renders()
        renders.render(Rectangle().translationY(ball.projectedValue).node)
        cycle(at: 0)

        let run = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 50)

        XCTAssertNil(run.resultSoFar, "the host has it, and has not answered")
        XCTAssertEqual(ball.wrappedValue, 50)
        cycle(at: 16)
        let crossed = try XCTUnwrap(Renderer.shared.board.whole(ball.number))
        XCTAssertEqual(ImageBytes.lane(0, of: crossed), 0, "the host is handed where it stands")
        XCTAssertEqual(ImageBytes.lane(1, of: crossed), 50, "and where it goes")
        XCTAssertNotEqual(ball.projectedValue.storage.channelLanes?.law.kind, .custom, "under a law of the host's")
        _ = renders
    }

    /// AN ANIMATOR REPLACED IN ONE RENDER ANIMATES: who animates is settled once the whole pass is done, so the
    /// view that left and the one that came never stand as two.
    func testAnAnimatorReplacedInOneRenderAnimates() throws {
        let ball = State(wrappedValue: 0.0)
        var ran = (first: 0, second: 0)
        let renders = Renders()
        let dot = { Rectangle().translationY(ball.projectedValue).id("dot").node }
        renders.render(stack([
            dot(),
            Rectangle().engine(animating: ball.projectedValue) { _, motion in ran.first += 1; motion.finish(); return .wait }
                .id("first").node,
        ], id: "root"))
        cycle(at: 0)
        XCTAssertEqual(ran.first, 1)

        renders.render(stack([
            dot(),
            Rectangle().engine(animating: ball.projectedValue) { _, motion in ran.second += 1; motion.finish(); return .wait }
                .id("second").node,
        ], id: "root"))
        let run = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 30)
        cycle(at: 16).forEach { HostBoundary.complete($0.completion, as: $0.result) }

        XCTAssertGreaterThan(ran.second, 0, "the animator that came never ran")
        XCTAssertEqual(run.resultSoFar, .reached(.animated), "and the movement is its own to end: two never stood")
        _ = renders
    }

    /// TWO ANIMATORS DISAGREE, WHICHEVER MOUNTED FIRST: neither runs, the state's writes land at once, a movement
    /// of it is refused before anything is written, and both places are named. One gone, the other animates.
    func testTwoAnimatorsDisagreeAndNeitherRuns() throws {
        let ball = State(wrappedValue: 0.0)
        var ran = (first: 0, second: 0)
        let renders = Renders()
        let dot = { Rectangle().translationY(ball.projectedValue).id("dot").node }
        let first = {
            Rectangle().engine(animating: ball.projectedValue) { _, motion in ran.first += 1; motion.finish(); return .wait }
                .id("first").node
        }
        renders.render(stack([
            dot(), first(),
            Rectangle().engine(animating: ball.projectedValue) { _, motion in ran.second += 1; motion.finish(); return .wait }
                .id("second").node,
        ], id: "root"))
        cycle(at: 0)

        XCTAssertEqual(ran.first + ran.second, 0, "an animator ran while two stood")
        XCTAssertTrue(SaidOnce.shared.said("Views disagree on what moves"))
        XCTAssertEqual(try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 40).resultSoFar, .notStarted(.conflictingDeclarations))
        XCTAssertEqual(ball.wrappedValue, 0, "a refused movement wrote")

        ball.wrappedValue = 25
        cycle(at: 16)
        let crossed = try XCTUnwrap(Renderer.shared.board.whole(ball.number))
        XCTAssertEqual(ImageBytes.lane(0, of: crossed), 25, "a write lands at once while they disagree")

        renders.render(stack([dot(), first()], id: "root"))
        let run = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 60)
        cycle(at: 32).forEach { HostBoundary.complete($0.completion, as: $0.result) }
        XCTAssertGreaterThan(ran.first, 0, "left alone, the animator animates")
        XCTAssertEqual(run.resultSoFar, .reached(.animated))
    }

    /// A DISAGREEMENT ARISING ENDS THE ENGINE'S MOVEMENT SUPERSEDED: a second animator coming beside the one
    /// that animates the state takes the movement from it, and the state stands at its destination.
    func testADisagreementArisingEndsTheEnginesMovementSuperseded() throws {
        let ball = State(wrappedValue: 0.0)
        let renders = Renders()
        let dot = { Rectangle().translationY(ball.projectedValue).id("dot").node }
        let walking = {
            Rectangle().engine(animating: ball.projectedValue) { _, motion in
                motion.update(value: motion.value + 1, velocity: 60)
                return .again
            }.id("walking").node
        }
        renders.render(stack([dot(), walking()], id: "root"))
        cycle(at: 0)
        let run = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 80)
        cycle(at: 16)
        XCTAssertNil(run.resultSoFar)

        renders.render(stack([
            dot(), walking(),
            Rectangle().engine(animating: ball.projectedValue) { _, motion in motion.finish(); return .wait }
                .id("second").node,
        ], id: "root"))

        XCTAssertEqual(run.resultSoFar, .superseded, "the disagreement took the movement")
        cycle(at: 32)
        let crossed = try XCTUnwrap(Renderer.shared.board.whole(ball.number))
        XCTAssertEqual(ImageBytes.lane(0, of: crossed), 80, "put where it was going")
    }

    /// AN ANIMATOR BESIDE A DECLARED LAW DISAGREES WITH IT: a state an engine animates takes no law, so the two
    /// stand as two animators do.
    func testAnAnimatorBesideADeclaredLawDisagrees() throws {
        let ball = State(wrappedValue: 0.0)
        var ran = 0
        let renders = Renders()
        renders.render(stack([
            VStack {
                Rectangle().translationY(ball.projectedValue)
                    .engine(animating: ball.projectedValue) { _, motion in ran += 1; motion.finish(); return .wait }
            }.motionLaw(.eased(.milliseconds(200)), for: ball.projectedValue).id("page").node,
        ], id: "root"))
        cycle(at: 0)

        XCTAssertEqual(ran, 0, "the animator ran beside a law")
        XCTAssertTrue(SaidOnce.shared.said("Views disagree on what moves"))
        XCTAssertEqual(try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 40).resultSoFar, .notStarted(.conflictingDeclarations))
        _ = renders
    }

    /// LAWS OF A STATE'S PARTS GONE ONE BY ONE GIVE IT BACK TO ITS ANIMATOR, AND THEN TO THE HOST: each part is
    /// weighed again as the whole's verdict changes, so none keeps a disagreement that no longer stands.
    func testLawsOfPartsGoneOneByOneLeaveNoDisagreementBehind() throws {
        let place = State(wrappedValue: Point(x: 0, y: 0))
        var ran = 0
        let renders = Renders()
        let shown = { Rectangle().translationX(place.projectedValue.x).id("shown").node }
        let animator = {
            Rectangle().engine(animating: place.projectedValue) { _, motion in ran += 1; motion.finish(); return .wait }
                .id("animator").node
        }
        let law = { (id: String, part: Binding<Double>) in
            VStack {}.motionLaw(.eased(.milliseconds(400)), for: part).id(id).node
        }
        renders.render(stack([
            shown(), animator(), law("x", place.projectedValue.x), law("y", place.projectedValue.y),
        ], id: "root"))
        cycle(at: 0)
        XCTAssertEqual(ran, 0, "an animator ran beside the laws of its state's parts")

        renders.render(stack([shown(), animator(), law("y", place.projectedValue.y)], id: "root"))
        renders.render(stack([shown(), animator()], id: "root"))
        let run = try XCTUnwrap(place.projectedValue.motionChannel).move(to: Point(x: 10, y: 10))
        cycle(at: 16).forEach { HostBoundary.complete($0.completion, as: $0.result) }
        XCTAssertGreaterThan(ran, 0, "the laws gone, the animator animates")
        XCTAssertEqual(run.resultSoFar, .reached(.animated))

        renders.render(stack([shown()], id: "root"))
        place.wrappedValue.x = 50
        let field = try XCTUnwrap(place.projectedValue.x.storage.channelLanes, "the field shown has channel lanes")
        XCTAssertEqual(field.destination, 50)
        XCTAssertNotEqual(field.value, 50, "the host animates the field's next destination: no disagreement was left")
    }

    /// THE ANIMATOR GONE, ITS MOVEMENT ENDS DETACHED AND THE STATE IS THE HOST'S AGAIN: whoever still shows the
    /// state stands at its destination, and the next destination travels under the state's law.
    func testAnAnimatorLeavingHandsTheStateBack() throws {
        let ball = State(wrappedValue: 0.0)
        let renders = Renders()
        let dot = { Rectangle().translationY(ball.projectedValue).id("dot").node }
        renders.render(stack([
            dot(),
            Rectangle().engine(animating: ball.projectedValue) { _, motion in
                motion.update(value: motion.value + 1, velocity: 60)
                return .again
            }.id("animator").node,
        ], id: "root"))
        cycle(at: 0)

        let run = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 80)
        cycle(at: 16)
        XCTAssertNil(run.resultSoFar)

        renders.render(stack([dot()], id: "root"))
        XCTAssertEqual(run.resultSoFar, .detached, "the animator left with its movement open")
        cycle(at: 32)
        var crossed = try XCTUnwrap(Renderer.shared.board.whole(ball.number))
        XCTAssertEqual(ImageBytes.lane(0, of: crossed), 80, "whoever shows it still stands at its destination")
        XCTAssertNotEqual(ball.projectedValue.storage.channelLanes?.law.kind, .custom, "and the state has a law again")

        ball.wrappedValue = 10
        cycle(at: 48)
        crossed = try XCTUnwrap(Renderer.shared.board.whole(ball.number))
        XCTAssertEqual(ImageBytes.lane(0, of: crossed), 80, "the next destination is the host's to animate to")
        XCTAssertEqual(ImageBytes.lane(1, of: crossed), 10)
    }

    /// THE HOST'S LATE WORD ON THE ENGINE'S LAST FRAME MOVES NOTHING: what the host was handed while the engine
    /// animated it lands as its own destination, and a report of it after the animator left does not take the
    /// state's destination back to that frame.
    func testAHostsLateReportOfTheEnginesLastFrameMovesNothing() throws {
        let ball = State(wrappedValue: 0.0)
        let renders = Renders()
        let dot = { Rectangle().translationY(ball.projectedValue).id("dot").node }
        renders.render(stack([
            dot(),
            Rectangle().engine(animating: ball.projectedValue) { _, motion in
                motion.update(value: motion.value + 5, velocity: 300)
                return .again
            }.id("animator").node,
        ], id: "root"))
        cycle(at: 0)
        ball.wrappedValue = 80
        cycle(at: 16)
        cycle(at: 32)
        let (binding, handed) = try XCTUnwrap(HostAnimatorReport.standing(ball.number))
        XCTAssertLessThan(handed.destination.first ?? 80, 80, "the host is handed the engine's frame")

        renders.render(stack([dot()], id: "root"))
        let landed = HostChannelLanes(
            value: handed.destination, destination: handed.destination, velocity: handed.velocity.map { _ in 0 },
            law: handed.law, completion: handed.completion, stopped: handed.stopped)
        XCTAssertFalse(
            HostBoundary.report(landed, updating: [.value, .destination, .velocity], through: binding),
            "the frame it was handed under the engine is no report of the host's")
        cycle(at: 48)
        XCTAssertEqual(ball.wrappedValue, 80, "the author's destination stands")
    }

    /// AN ANIMATOR THAT COMES WHILE THE HOST ANIMATES THE STATE GOES ON FROM THERE: its first frame reads where the
    /// host shows the value and how fast it goes.
    func testAnAnimatorComingMidAnimationStartsWhereTheHostShowsIt() throws {
        let ball = State(wrappedValue: 0.0)
        var first: (value: Double, velocity: Double)?
        let renders = Renders()
        let dot = { Rectangle().translationY(ball.projectedValue).id("dot").node }
        renders.render(stack([dot()], id: "root"))
        cycle(at: 0)
        ball.wrappedValue = 100
        cycle(at: 16)
        let image = try XCTUnwrap(ball.projectedValue.storage.channelImage())
        image.took(ChannelSample(value: [40], destination: [100], velocity: [250]))

        renders.render(stack([
            dot(),
            Rectangle().engine(animating: ball.projectedValue) { _, motion in
                if first == nil { first = (motion.value, motion.velocity) }
                motion.finish()
                return .wait
            }.id("animator").node,
        ], id: "root"))
        _ = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 120)
        cycle(at: 32)

        XCTAssertEqual(first?.value, 40, "the animator began where the host showed the value")
        XCTAssertEqual(first?.velocity, 250, "as fast as it went")
    }

    /// AN ENGINE SAMPLING A STATE AN ANIMATOR WALKS READS THE FRAME THE ANIMATOR GAVE, WHATEVER THEIR PRIORITIES:
    /// the animator runs first though its priority comes last, and the sample is this frame's.
    func testASamplerOfAnAnimatedStateReadsThisFramesStepWhateverItsPriority() throws {
        let ball = State(wrappedValue: 0.0)
        var (stepped, read) = ([Double](), [Double]())
        let renders = Renders()
        renders.render(stack([
            Rectangle().translationY(ball.projectedValue)
                .engine(animating: ball.projectedValue, priority: 10) { _, motion in
                    let next = motion.value + 10
                    guard next < motion.destination else {
                        motion.finish()
                        return .wait
                    }
                    motion.update(value: next, velocity: 600)
                    stepped.append(next)
                    return .again
                }.id("animator").node,
            Rectangle().engine(sampling: ball.projectedValue, priority: -10) { _, sample in
                read.append(sample.value)
                return .wait
            }.id("sampler").node,
        ], id: "root"))
        cycle(at: 0)

        ball.wrappedValue = 50
        read.removeAll()
        for frame in 1...4 { cycle(at: Double(frame) * 16) }

        XCTAssertEqual(stepped, [10, 20, 30, 40])
        XCTAssertEqual(read, stepped, "the sampler read each frame's step on that frame")
        _ = renders
    }

    /// ONE NUMBER OF A STATE TAKES NO ANIMATOR: an engine animates a whole state, so one given a field is refused,
    /// said, and never runs.
    func testAnAnimatorOfOneNumberOfAStateIsRefused() {
        let place = State(wrappedValue: Point(x: 0, y: 0))
        var ran = 0
        let renders = Renders()
        renders.render(
            Rectangle().translationX(place.projectedValue.x)
                .engine(animating: place.projectedValue.x) { _, _ in ran += 1; return .wait }.node)
        cycle(at: 0)

        XCTAssertEqual(ran, 0)
        XCTAssertTrue(SaidOnce.shared.said("animates a whole state"))
        _ = renders
    }

    /// A TOKEN IS GOOD FOR ITS CALL ALONE: kept, it writes nothing on a later frame.
    func testATokenKeptPastItsCallWritesNothing() throws {
        let ball = State(wrappedValue: 0.0)
        var kept: EngineMotion<Double>?
        let renders = Renders()
        renders.render(
            Rectangle().translationY(ball.projectedValue)
                .engine(animating: ball.projectedValue) { _, motion in
                    kept = motion
                    return .wait
                }.node)
        cycle(at: 0)

        let stale = try XCTUnwrap(kept)
        stale.update(value: 77, velocity: 5)
        stale.finish()

        XCTAssertEqual(stale.value, 0, "a kept token moved the value")
        cycle(at: 16)
        XCTAssertNil(ball.projectedValue.channelSample, "and offered no sample")
        _ = renders
    }

    /// LESS MOTION ASKED FOR lands the value for the engine: the author's arithmetic is not run, and the movement
    /// says why it arrived at once.
    func testReducedMotionLandsItAboveTheAnimator() throws {
        let handle = Handle()
        let renders = Renders()
        renders.render(Dot(handle: handle).node)
        let offset = try XCTUnwrap(handle.offset)
        cycle(at: 0)
        let ranBefore = handle.ran

        let run = try XCTUnwrap(offset.motionChannel).move(to: 90)
        let answered = cycle(at: 16, reducesMotion: true)
        answered.forEach { HostBoundary.complete($0.completion, as: $0.result) }

        XCTAssertEqual(run.resultSoFar, .reached(.immediate(.reducedMotion)))
        XCTAssertEqual(offset.channelSample?.value, 90)
        XCTAssertEqual(handle.ran, ranBefore, "the author's arithmetic ran with less motion asked for")
        _ = renders
    }

    /// `.wait` IS NO ARRIVAL: an engine that waits without finishing leaves the movement open.
    func testWaitingIsNotFinishing() throws {
        let ball = State(wrappedValue: 0.0)
        let renders = Renders()
        renders.render(
            Rectangle().translationY(ball.projectedValue)
                .engine(animating: ball.projectedValue) { _, motion in
                    motion.update(value: motion.value + 1, velocity: 0)
                    return .wait
                }.node)
        cycle(at: 0)

        let run = try XCTUnwrap(ball.projectedValue.motionChannel).move(to: 10)
        for frame in 1...5 { cycle(at: Double(frame) * 16).forEach { HostBoundary.complete($0.completion, as: $0.result) } }

        XCTAssertNil(run.resultSoFar, "the engine waits for its next input: it never said it arrived")
        _ = renders
    }

    /// Runs the display's cycle at `time`, as the host does, and answers what an engine finished in it.
    @discardableResult
    private func cycle(at time: Double, reducesMotion: Bool = false) -> [HostFinishedMotion] {
        HostBoundary.cycle(now: time, reducesMotion: reducesMotion).finished
    }
}

/// Where the dot's state is lent out to the test, how often its arithmetic ran, what an engine sampling it read,
/// and a call's motion kept past it.
@MainActor
private final class Handle {
    var offset: Binding<Double>?
    var ran = 0
    var read: [(value: Double, destination: Double, velocity: Double)] = []
    var kept: EngineMotion<Double>?
}

/// A dot an engine of its own springs to where its state is sent - and another engine samples, where `sampled`.
private struct Dot: View {
    @State private var offset = 0.0
    let handle: Handle
    var sampled = false

    var body: some View {
        handle.offset = $offset
        let dot = Rectangle().translationX($offset)
        let read = sampled
            ? dot.engine(sampling: $offset) { _, sample in
                handle.read.append((sample.value, sample.destination, sample.velocity))
                return .wait
            }
            : dot
        return read
            .engine(animating: $offset) { cycle, motion in
                handle.ran += 1
                let seconds = cycle.elapsedSeconds
                let pull = (motion.destination - motion.value) * 180 - motion.velocity * 12
                let velocity = motion.velocity + pull * seconds
                let value = motion.value + velocity * seconds
                guard abs(motion.destination - value) > 0.5 || abs(velocity) > 1 else {
                    motion.finish()
                    return .wait
                }
                motion.update(value: value, velocity: velocity)
                return .again
            }
    }
}

/// A dot whose engine finishes and then, wrongly, moves the value on in the same frame.
private struct Overshooting: View {
    @State private var offset = 0.0
    let handle: Handle

    var body: some View {
        handle.offset = $offset
        return Rectangle()
            .translationX($offset)
            .engine(animating: $offset) { _, motion in
                motion.finish()
                motion.update(value: motion.destination + 10, velocity: 0)
                return .wait
            }
    }
}

/// A dot whose engine puts the value at its destination, still, and waits without finishing - or asks again.
private struct Settling: View {
    @State private var offset = 0.0
    let handle: Handle
    var again = false

    var body: some View {
        handle.offset = $offset
        return Rectangle()
            .translationX($offset)
            .engine(animating: $offset) { _, motion in
                handle.ran += 1
                motion.update(value: motion.destination, velocity: 0)
                return again ? .again : .wait
            }
    }
}

/// Two numbers an engine moves one of.
private struct Duo: LayoutParameters {
    var x = 0.0
    var y = 0.0

    static var axes: [WritableKeyPath<Duo, Double>] { [\.x, \.y] }
}

/// Where the drifter's state is lent out.
@MainActor
private final class DuoHandle {
    var duo: Binding<Duo>?
}

/// A view whose engine steps x ten a frame to its destination and leaves y where it is.
private struct Drifter: View {
    @State private var duo = Duo()
    let handle: DuoHandle

    var body: some View {
        handle.duo = $duo
        return PlacementLayout([0], parameters: $duo) { Text("\($0)") } placements: { _, _ in [] }
            .engine(animating: $duo) { _, motion in
                var value = motion.value
                let left = motion.destination.x - value.x
                value.x += min(abs(left), 10) * (left < 0 ? -1 : 1)
                guard value.x != motion.destination.x else {
                    motion.finish()
                    return .wait
                }
                motion.update(value: value, velocity: [600, 0])
                return .again
            }
    }
}

/// A dot whose engine finishes at once and keeps the call's motion past it.
private struct Keeping: View {
    @State private var offset = 0.0
    let handle: Handle

    var body: some View {
        handle.offset = $offset
        return Rectangle()
            .translationX($offset)
            .engine(animating: $offset) { _, motion in
                motion.finish()
                handle.kept = motion
                return .wait
            }
    }
}
