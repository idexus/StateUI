// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// How an animated state travels on its channel.
//
// A state is DISCRETE - reading it answers the destination, writing it sends the value there - and its channel is
// how the host shows it between two destinations: the sample of a frame, the law the value travels under, and the
// road to send it somewhere and wait. What these pin is that road, the law's two homes (the declaration and the
// lanes) and what a state an engine animates leaves to the engine.
//
// A channel's life is ChannelLifetimeTests', the engine that animates EngineMotionTests', what samples a state
// PresentationEngineTests'.

import XCTest
@_spi(Host) @testable import StateUI

@MainActor
final class AnimatedStateTests: XCTestCase {
    override func setUp() async throws {
        Renderer.shared.clearInvalidation()
        Renderer.shared.clearStates()
    }

    /// A MOVEMENT UNDER `.none` IS HANDED WITH NO WAY TO TRAVEL: the destination under the law that does not move,
    /// which the host puts its value at - the state holds it at once.
    /// A MOVEMENT OF A DERIVED STATE NOTHING SHOWS WRITES NOTHING: no receiver is found before the way back runs,
    /// so its source stands as it stood.
    func testAMovementOfADerivedStateNothingShowsWritesNothing() {
        let level = State(wrappedValue: 1.0)
        let width = level.projectedValue.convert({ $0 * 2 }, back: { $0 / 2 })

        let run = width.send(to: 10, under: nil)

        XCTAssertEqual(run.resultSoFar, .notStarted(.noConsumer))
        XCTAssertEqual(level.wrappedValue, 1, "nothing written")
    }

    func testAMovementUnderNoneIsHandedWithNoWayToTravel() throws {
        let box = State(wrappedValue: 0.0)
        Renders().render(Rectangle().translationX(box.projectedValue).node)

        box.wrappedValue = 400
        try XCTUnwrap(box.projectedValue.motionChannel).move(to: 240, .none)
        Renderer.shared.board.cycle(now: 16, reducesMotion: false)

        let (_, handed) = try XCTUnwrap(HostAnimatorReport.standing(box.number))
        XCTAssertEqual(handed.destination, [240], "handed where it is put")
        XCTAssertEqual(handed.law, MotionLaw.none, "under the law that does not move")
        XCTAssertEqual(box.wrappedValue, 240)
    }

    /// WHERE A THROW REACHES: as far as the value's speed for the motion's length over how steeply the motion sets
    /// out - a glide as `cubicOut` does, an eased motion on its curve; standing still, or under no motion, where it is.
    func testWhereAThrowReaches() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        XCTAssertNil(offset.projectedValue.channelSample, "nothing shows it: nothing carries it")

        Renders().render(ScrollView { Text("a") }.scrollOffset(offset.projectedValue).node)
        let (binding, standing) = try XCTUnwrap(HostAnimatorReport.standing(offset.number))
        let frame = { (velocity: [Double]) in
            HostBoundary.report(
                HostChannelLanes(
                    value: [100, 20], destination: [100, 20], velocity: velocity, law: standing.law,
                    completion: nil, stopped: 0),
                updating: .frame, through: binding, at: 16)
        }
        XCTAssertTrue(frame([600, -300]))
        let sample = { try XCTUnwrap(offset.projectedValue.channelSample) }

        let glided = try XCTUnwrap(sample().reach(.glide(longest: .milliseconds(900))))
        XCTAssertEqual(glided.x, 100 + 600 * 0.9 / 3, accuracy: 0.1, "a glide sets out as cubicOut does")
        XCTAssertEqual(glided.y, 20 - 300 * 0.9 / 3, accuracy: 0.1)
        let eased = try XCTUnwrap(sample().reach(.eased(.milliseconds(400), curve: .linear)))
        XCTAssertEqual(eased.x, 100 + 600 * 0.4, accuracy: 0.1)
        XCTAssertEqual(try sample().reach(.none), Point(x: 100, y: 20), "no motion carries it")

        XCTAssertTrue(frame([0, 0]))
        XCTAssertEqual(try sample().reach(.glide(longest: .milliseconds(900))), Point(x: 100, y: 20), "still, where it is")
    }

    /// A STATE NOTHING SHOWS IS WHERE IT IS WRITTEN; SHOWN, A WRITE MOVES THE DESTINATION ALONE. With no element
    /// showing the state nothing animates it, so a write is the whole of it - and once an element shows it, a write
    /// moves the destination and the host animates the value there.
    func testAStateNothingShowsIsWhereItIsWritten() throws {
        let fade = State(wrappedValue: 1.0)
        let renders = Renders()

        fade.wrappedValue = 0.2
        XCTAssertEqual(fade.wrappedValue, 0.2)
        XCTAssertNil(fade.projectedValue.channelSample, "nobody animates it")

        renders.render(Rectangle().opacity(fade.projectedValue).node)
        fade.wrappedValue = 0.9
        Renderer.shared.board.cycle(now: 16, reducesMotion: false)

        let (_, handed) = try XCTUnwrap(HostAnimatorReport.standing(fade.number))
        XCTAssertEqual(handed.destination, [0.9], "the destination moved")
        XCTAssertEqual(handed.value, [0.2], "and the value waits for the host to animate it")
        _ = renders
    }

    /// A WRITE LAYS ONLY ITS PART. A color read back through its type is eight
    /// bits a channel, and the host reports lanes between them: a move that laid
    /// the whole of its lanes again would say the value and the speed moved, and the
    /// host would start over from them. A stop names the lanes it stops - where
    /// they stand, where they are bound, which is there, and a still speed - so
    /// the host has nowhere left to travel on to.
    func testAChannelWriteLaysOnlyItsGroupOfLanes() throws {
        let wash = State(wrappedValue: Color(hex: 0x7C3AED))
        Renders().render(Rectangle().background(wash.projectedValue).node)
        let image = try XCTUnwrap(wash.storage.quietChannelImage())
        let board = Renderer.shared.board
        typealias Lanes = ChannelLanes<Color>

        // The host reports a frame on its way: lanes no eight bits say.
        func frame() {
            guard case .lanes(var lanes) = board.read(image, lanes: Lanes.lanes) else { return XCTFail("no channel lanes") }
            for lane in Lanes.range(of: .value).lowerBound..<Lanes.range(of: .velocity).upperBound
            where !Lanes.range(of: .destination).contains(lane) {
                lanes[lane] += 0.0137
            }
            board.told(
                ImageBytes.bytes(of: .lanes(lanes)), mask: Lanes.mask(of: .value) | Lanes.mask(of: .velocity), to: image)
        }

        frame()
        try XCTUnwrap(wash.projectedValue.motionChannel).move(to: Color(hex: 0xEA580C), .eased(.milliseconds(400)))
        let moved = image.sealed.last?.mask ?? 0
        XCTAssertEqual(moved & (Lanes.mask(of: .value) | Lanes.mask(of: .velocity)), 0, "a move leaves the value and the speed")
        XCTAssertNotEqual(moved & Lanes.mask(of: .destination), 0, "and lays where it goes")

        _ = Renderer.shared.hostCycle(now: 0, reducesMotion: false)
        frame()
        _ = Renderer.shared.hostCycle(now: 16, reducesMotion: false)
        try XCTUnwrap(wash.projectedValue.motionChannel).stop()
        let stopped = Lanes.mask(of: .value) | Lanes.mask(of: .destination) | Lanes.mask(of: .velocity)
            | Lanes.mask(of: .stopped)
        XCTAssertEqual(image.pendingMask, stopped, "a stop names the lanes it stops and its counter")
        guard case .lanes(let lanes) = board.read(image, lanes: Lanes.lanes) else { return XCTFail("no channel lanes") }
        XCTAssertEqual(
            Array(lanes[Lanes.range(of: .destination)]), Array(lanes[Lanes.range(of: .value)]),
            "bound for where it stands: the host travels on to nowhere")
        XCTAssertEqual(Array(lanes[Lanes.range(of: .velocity)]), [0, 0, 0, 0])
    }

    /// A MOVE LAYS ONLY THE LANES IT CHANGES, so the host leaves another lane's travel as it was; a move to where
    /// every lane is going already lays them all, a fresh movement its waiter hears end.
    func testAMoveLaysOnlyTheLanesItChanges() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        Renders().render(ScrollView { Text("a") }.scrollOffset(offset.projectedValue).node)
        let image = try XCTUnwrap(offset.storage.quietChannelImage())
        typealias Lanes = ChannelLanes<Point>
        let y = CarriedImage.bit(of: Lanes.range(of: .destination).lowerBound + 1)

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 10, y: 0))
        XCTAssertEqual((image.sealed.last?.mask ?? 0) & y, 0, "the lane it does not change, left alone")

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 10, y: 0))
        XCTAssertNotEqual((image.sealed.last?.mask ?? 0) & y, 0, "every lane laid again where none changes")
        XCTAssertEqual(image.sealed.count, 2, "each movement a crossing of its own")
    }

    /// A LAW GIVEN TO A MOVE IS THAT MOVE'S ALONE: the value travels under it, the law declared for it standing,
    /// and the next write that names no law - an assignment, or a move without one - travels under the declared
    /// law again.
    func testALawGivenToAMoveIsThatMovesAlone() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        let renders = Renders()
        renders.render(ScrollView { Text("a") }.scrollOffset(offset.projectedValue)
            .motionLaw(.spring(), for: offset.projectedValue).node)
        let image = try XCTUnwrap(offset.storage.quietChannelImage())
        let slow = MotionLaw.eased(.milliseconds(2000))
        var now = 0.0
        let crossing = { () -> MotionLaw? in
            now += 16
            Renderer.shared.board.cycle(now: now, reducesMotion: false)
            return self.law(crossing: image)
        }

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 0, y: 5), slow)
        XCTAssertEqual(crossing(), slow, "the move travels under the law it was given")

        offset.wrappedValue = Point(x: 0, y: 0)
        XCTAssertEqual(crossing(), .spring(), "an assignment travels under the declared law")

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 0, y: 5), slow)
        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 0, y: 1))
        XCTAssertEqual(crossing(), .spring(), "and so does a move that names none")
        _ = renders
    }

    /// `.none` given to a move is the law that does not move, never "no law given": the value travels under it, not
    /// under the one declared for it.
    func testAMoveGivenNoMotionTravelsUnderNone() throws {
        let offset = State(wrappedValue: Point(x: 0, y: 0))
        let renders = Renders()
        renders.render(ScrollView { Text("a") }.scrollOffset(offset.projectedValue)
            .motionLaw(.spring(), for: offset.projectedValue).node)
        let image = try XCTUnwrap(offset.storage.quietChannelImage())

        try XCTUnwrap(offset.projectedValue.motionChannel).move(to: Point(x: 0, y: 5), .none)
        Renderer.shared.board.cycle(now: 16, reducesMotion: false)

        XCTAssertEqual(law(crossing: image), MotionLaw.none, "the law it was given, `.none`")
        _ = renders
    }

    /// A LAW ON THE IMAGE STANDS AT THE CROSSING. `.inherited` is a REQUEST -
    /// the crossing answers it with the law the state resolved, the one
    /// declared for its binding, else the application's - and anything else
    /// is an answer already given, which the crossing leaves alone. So one
    /// state shown by an element can travel the application's way while
    /// another, on the SAME element, travels its own.
    func testAValuesOwnLawSurvivesTheCrossingAndInheritedDoesNot() {
        let asked = CarriedImage(ImageBytes.bytes(of: ChannelLanes(0.0).carried))
        let stated = CarriedImage(
            ImageBytes.bytes(of: ChannelLanes(0.0, law: .spring()).carried))

        for image in [asked, stated] {
            image.door = .animated
            image.inherited = .eased(.milliseconds(200))
        }

        XCTAssertEqual(law(crossing: asked), .eased(.milliseconds(200)),
                       "`.inherited` is answered by the law the state resolved")
        XCTAssertEqual(law(crossing: stated), .spring(),
                       "a law the value states is left alone")
    }

    /// A HOST'S REPORT IS NO WORD ON A STATE AN ENGINE ANIMATES: the host is handed the engine's frame as its
    /// destination, lands there and says so every frame; the destination the author wrote, which the host never
    /// saw, stands, and so does what the engine says of the value.
    func testAHostsReportLeavesAStateAnEngineAnimatesAlone() throws {
        let handle = EngineHandle()
        let renders = Renders()
        renders.render(EngineDot(handle: handle).node)
        let board = Renderer.shared.board
        board.cycle(now: 0, reducesMotion: false)

        let offset = try XCTUnwrap(handle.offset)
        let number = try XCTUnwrap(offset.storage.channelImage()?.number)
        offset.wrappedValue = 120
        _ = renders.revisit(changed: Renderer.shared.pendingChanges)
        for frame in 1...150 {
            board.cycle(now: Double(frame) * 16, reducesMotion: false)
            let (binding, handed) = try XCTUnwrap(HostAnimatorReport.standing(number))
            let landed = HostChannelLanes(
                value: handed.destination, destination: handed.destination, velocity: handed.velocity.map { _ in 0 },
                law: handed.law, completion: handed.completion, stopped: handed.stopped)
            XCTAssertFalse(
                HostBoundary.report(landed, updating: [.value, .destination, .velocity], through: binding),
                "the engine's state is not the host's to report")
        }

        XCTAssertEqual(offset.wrappedValue, 120, "the author's destination stands")
        XCTAssertEqual(
            try XCTUnwrap(offset.channelSample).value, 120, accuracy: 0.5, "the engine animated the value there")
    }

    /// A STATE THE HOST FEEDS - what an element's host measures - has no channel and no sample: the host writes it,
    /// and nothing animates it.
    func testAFedStateHasNoChannel() {
        let room = State(wrappedValue: Rect(x: 0, y: 0, width: 0, height: 0))

        _ = Renders().render(VStack { Caliper().measured(into: room.projectedValue) }.node)
        room.wrappedValue = Rect(x: 1, y: 2, width: 3, height: 4)

        XCTAssertNil(room.projectedValue.channelSample)
        XCTAssertNil(room.projectedValue.motionChannel, "nothing is commanded to the host's own measurement")
        XCTAssertNil(room.projectedValue.storage.channelImage(), "and it stays the host's to write")
    }

    /// The law lying in a crossing's bytes, read the way the host reads it.
    private func law(crossing image: CarriedImage) -> MotionLaw? {
        let bytes = image.crossing()

        guard let door = image.door,
              let at = LawLanes.within(door, lanes: bytes.count / 8)
        else { return nil }

        return LawLanes.motion(
            of: (0..<LawLanes.lanes).map { ImageBytes.lane(at + $0, of: bytes) })
    }
}

/// Where the dot's state is lent out to the test.
@MainActor
private final class EngineHandle {
    var offset: Binding<Double>?
}

/// A dot an engine of its own springs to where its state is sent, as the Gallery's Engine animation does.
private struct EngineDot: View {
    @State private var offset = 0.0
    let handle: EngineHandle

    var body: some View {
        handle.offset = $offset
        return Rectangle()
            .translationX($offset)
            .engine(animating: $offset) { cycle, motion in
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
