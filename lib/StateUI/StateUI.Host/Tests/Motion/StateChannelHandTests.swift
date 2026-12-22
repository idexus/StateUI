// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A lane of a state a hand holds: shown where the hand holds it and bound for where it would rest, the other
/// lanes traveling on; let go, sent on as the user's; and a program's write of it taking it from the hand, or
/// waiting for the hand to let go.
@MainActor
final class StateChannelHandTests: XCTestCase {
    private let linear = MotionLaw.eased(.milliseconds(200), curve: .linear)

    /// Channels with one state of two lanes, standing at `value` and going to `destination`.
    private func channels(
        value: [Double] = [0, 0], destination: [Double] = [0, 0], completion: Int? = nil
    ) -> (StateChannels, Animator) {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        channels.attach(5)
        let standing = HostChannelLanes(
            value: value, destination: destination, velocity: [0, 0], law: linear, completion: completion,
            stopped: 0)
        _ = channels.standingValue(
            for: HostStateAttachment(state: 5, direction: .inOut, door: .animated, laneKind: .number),
            from: HostBoundary.value(of: standing), now: 0, reducesMotion: false)
        _ = channels.takeFrames()
        _ = channels.takeCompletions()
        return (channels, animator)
    }

    /// The program writes the destinations `to`, naming the lanes in `lanes`, at `now`.
    private func write(
        _ channels: StateChannels, to: [Double], lanes: [Int], completion: Int? = nil, at now: Double
    ) {
        var changed: UInt64 = 0
        for lane in lanes { changed |= 1 << UInt64(2 + lane) }
        if completion != nil { changed |= 1 << UInt64(6 + 3) }
        let standing = HostChannelLanes(
            value: [0, 0], destination: to, velocity: [0, 0], law: linear, completion: completion, stopped: 0)
        channels.receive(
            HostStateChange(state: 5, changed: changed, value: HostBoundary.value(of: standing)), now: now,
            reducesMotion: false)
    }

    /// A HELD LANE IS SHOWN UNDER THE HAND AND BOUND FOR ITS REST, said as the user's - and the lane beside it
    /// travels on as it was.
    func testAHeldLaneIsShownUnderTheHandAndTheOtherTravelsOn() throws {
        let (channels, animator) = channels(destination: [1, 1])

        channels.follow(animator.advance(to: 100))
        _ = channels.takeFrames()
        XCTAssertTrue(channels.hold(5, [HeldLane(lane: 0, value: 0.4, destination: 0)]))

        let held = try XCTUnwrap(channels.takeFrames().last)
        XCTAssertEqual(held.origin, .user)
        XCTAssertEqual(held.reported, .position, "its destination moved: the state is told")
        XCTAssertEqual(held.standing.value[0], 0.4)
        XCTAssertEqual(held.standing.destination[0], 0)
        XCTAssertEqual(held.standing.velocity[0], 0)
        XCTAssertEqual(channels.held(5), [0])

        channels.follow(animator.advance(to: 150))
        let frame = try XCTUnwrap(channels.takeFrames().last)
        XCTAssertEqual(frame.standing.value[0], 0.4, "the hand's lane stands under the hand")
        XCTAssertEqual(frame.standing.value[1], 0.75, accuracy: 0.000_001, "the other lane's run goes on")
    }

    /// A HAND MOVING BETWEEN TWO SNAPS SAYS A FRAME, NOT A DESTINATION: where the lane would rest did not change,
    /// so the state hears nothing of where it is going.
    func testAHoldThatNamesNoNewRestSaysAFrame() throws {
        let (channels, _) = channels()

        channels.hold(5, [HeldLane(lane: 0, value: 0.2, destination: 0)])
        XCTAssertEqual(try XCTUnwrap(channels.takeFrames().last).reported, .frame)

        channels.hold(5, [HeldLane(lane: 0, value: 0.6, destination: 1)])
        XCTAssertEqual(try XCTUnwrap(channels.takeFrames().last).reported, .position)
    }

    /// LET GO, THE LANES SET OUT TOGETHER FROM WHERE THE HAND LEFT THEM, each at its speed, under the law given -
    /// one run, said as the user's - and land on their destinations.
    func testLetGoTheLanesGoOnTogetherUnderTheLawGiven() throws {
        let (channels, animator) = channels()

        channels.hold(5, [HeldLane(lane: 0, value: 0.5, destination: 1), HeldLane(lane: 1, value: 0.2, destination: 0)])
        _ = channels.takeFrames()
        channels.release(
            5,
            [
                ReleasedLane(lane: 0, from: 0.5, destination: 1, velocity: 0),
                ReleasedLane(lane: 1, from: 0.2, destination: 0, velocity: 0),
            ],
            under: .eased(.milliseconds(100), curve: .linear), now: 1_000, reducesMotion: false)

        let sent = try XCTUnwrap(channels.takeFrames().last)
        XCTAssertEqual(sent.origin, .user)
        XCTAssertEqual(sent.reported, .position)
        XCTAssertEqual(sent.standing.destination, [1, 0])
        XCTAssertTrue(channels.held(5).isEmpty)

        channels.follow(animator.advance(to: 1_050))
        let half = try XCTUnwrap(channels.takeFrames().last)
        XCTAssertEqual(half.standing.value[0], 0.75, accuracy: 0.000_001)
        XCTAssertEqual(half.standing.value[1], 0.1, accuracy: 0.000_001)

        channels.follow(animator.advance(to: 1_100))
        XCTAssertEqual(try XCTUnwrap(channels.takeFrames().last).standing.value, [1, 0])
    }

    /// A LANE THAT STAYS RESTS WHERE IT IS LET GO, with no travel: it sets out from its rest.
    func testALaneLetGoAtItsRestTravelsNowhere() throws {
        let (channels, animator) = channels()

        channels.hold(5, [HeldLane(lane: 0, value: 0.37, destination: 0.37)])
        channels.release(
            5, [ReleasedLane(lane: 0, from: 0.37, destination: 0.37, velocity: 0)], now: 16, reducesMotion: false)

        let rested = try XCTUnwrap(channels.takeFrames().last)
        XCTAssertEqual(rested.standing.value[0], 0.37)
        XCTAssertFalse(animator.isMoving, "nothing travels")
    }

    /// A PROGRAM'S WRITE TAKES THE LANE FROM THE HAND, unless the hand waits for it: whoever holds it is asked to
    /// let go first, and the write travels from where the hand held the lane.
    func testAProgramsWriteTakesTheLaneFromTheHand() throws {
        let (channels, animator) = channels()
        var asked: [(state: Int32, lanes: [Int])] = []
        channels.interrupts = { asked.append(($0, $1)) }

        channels.hold(5, [HeldLane(lane: 0, value: 0.5, destination: 0)])
        _ = channels.takeFrames()
        write(channels, to: [1, 0], lanes: [0], at: 0)

        XCTAssertEqual(asked.map(\.state), [5])
        XCTAssertEqual(asked.first?.lanes, [0])
        XCTAssertTrue(channels.held(5).isEmpty, "the hand holds it no longer")

        channels.follow(animator.advance(to: 100))
        let frame = try XCTUnwrap(channels.takeFrames().last)
        XCTAssertEqual(frame.standing.value[0], 0.75, accuracy: 0.000_001, "from under the hand, halfway on")
    }

    /// A WRITE OF A LANE NO HAND HOLDS ASKS NOBODY, the lane beside it held or not.
    func testAWriteOfAnotherLaneLeavesTheHandItsOwn() throws {
        let (channels, _) = channels()
        var asked = 0
        channels.interrupts = { _, _ in asked += 1 }

        channels.hold(5, [HeldLane(lane: 0, value: 0.5, destination: 0)])
        write(channels, to: [0, 1], lanes: [1], at: 0)

        XCTAssertEqual(asked, 0)
        XCTAssertEqual(channels.held(5), [0])
    }

    /// A HAND THAT WAITS KEEPS THE LANE: the program's write is the state's destination at once, the lane stays
    /// under the hand, a move after it names no rest over it - and let go, the lane goes where the program sent it
    /// last, under the state's own law, answering that write's waiter.
    func testAHandThatWaitsKeepsTheLaneAndGoesWhereTheProgramSentItLast() throws {
        let (channels, animator) = channels()
        var asked = 0
        channels.interrupts = { _, _ in asked += 1 }

        channels.hold(5, [HeldLane(lane: 0, value: 0.5, destination: 0)], defers: true)
        write(channels, to: [3, 0], lanes: [0], at: 0)
        write(channels, to: [2, 0], lanes: [0], completion: -9, at: 0)
        XCTAssertEqual(asked, 0, "the hand is not asked to let go")
        XCTAssertEqual(channels.standing(5, now: 0)?.value[0], 0.5, "the lane stays under the hand")
        XCTAssertEqual(channels.standing(5, now: 0)?.destination[0], 2, "bound for where the program sent it last")

        _ = channels.takeFrames()
        channels.hold(5, [HeldLane(lane: 0, value: 0.7, destination: 1)], defers: true)
        let moved = try XCTUnwrap(channels.takeFrames().last)
        XCTAssertEqual(moved.reported, .frame, "the hand names no rest over the program's")
        XCTAssertEqual(moved.standing.destination[0], 2)

        channels.release(
            5, [ReleasedLane(lane: 0, from: 0.7, destination: 1, velocity: 4)],
            under: .eased(.milliseconds(50), curve: .linear), now: 0, reducesMotion: false)
        XCTAssertEqual(try XCTUnwrap(channels.takeFrames().last).standing.destination[0], 2)

        channels.follow(animator.advance(to: 100))
        XCTAssertEqual(
            try XCTUnwrap(channels.takeFrames().last).standing.value[0], 1.35, accuracy: 0.000_001,
            "halfway there under the state's own 200 milliseconds")
        channels.follow(animator.advance(to: 200))
        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -9, result: .reached)])
    }

    /// ONE COMMAND THE HAND WAITED FOR ANSWERS ONCE, AS ITS LAST NUMBER ARRIVES: let go with numbers of different
    /// resting laws, its numbers still go on as the one run it sent.
    func testOneCommandAHandWaitedForAnswersOnceAsItsLastNumberArrives() throws {
        let (channels, animator) = channels()
        channels.restingLaw = { _, lane in lane == 0 ? MotionLaw.none : self.linear }

        channels.hold(5, [HeldLane(lane: 0, value: 2, destination: 2), HeldLane(lane: 1, value: 0, destination: 0)],
                      defers: true)
        write(channels, to: [2, 2], lanes: [0, 1], completion: -9, at: 0)
        channels.release(5, [
            ReleasedLane(lane: 0, from: 2, destination: 2, velocity: 0),
            ReleasedLane(lane: 1, from: 0, destination: 0, velocity: 0),
        ], now: 0, reducesMotion: false)
        XCTAssertEqual(channels.takeCompletions(), [], "answered before its last number arrived")

        channels.follow(animator.advance(to: 200))
        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -9, result: .reached)])
    }

    /// NUMBERS LET GO UNDER LAWS OF THEIR OWN ARE SAID ONCE, as they stand once all set out - no half-way value of
    /// the state between.
    func testNumbersLetGoUnderLawsOfTheirOwnAreSaidOnce() throws {
        let (channels, _) = channels(value: [1, 1], destination: [1, 1])
        channels.restingLaw = { _, lane in lane == 0 ? MotionLaw.none : self.linear }

        channels.release(5, [
            ReleasedLane(lane: 0, from: 1, destination: 2, velocity: 0),
            ReleasedLane(lane: 1, from: 1, destination: 2, velocity: 0),
        ], now: 0, reducesMotion: false)

        let said = channels.takeFrames()
        XCTAssertEqual(said.count, 1, "said once")
        XCTAssertEqual(said.first?.standing.destination, [2, 2])
    }

    /// A STATE WITH NO CHANNEL HOLDS NOTHING: nothing shows it, so no hand has it.
    func testAStateWithNoChannelIsNotHeld() {
        let channels = StateChannels(animator: Animator())

        XCTAssertFalse(channels.hold(3, [HeldLane(lane: 0, value: 1, destination: 1)]))
        XCTAssertFalse(channels.release(3, [], now: 0, reducesMotion: false))
        XCTAssertNil(channels.standing(3, now: 0))
    }

    /// One number travels while the other waits under a hand. The movement belongs to both.
    func testAMovementWaitsForItsHeldNumberAfterItsFreeNumberArrives() throws {
        let (channels, animator) = channels()
        channels.hold(5, [HeldLane(lane: 0, value: 0, destination: 0)], defers: true)
        write(channels, to: [2, 2], lanes: [0, 1], completion: -9, at: 0)
        channels.follow(animator.advance(to: 200))

        XCTAssertEqual(channels.standing(5)?.value, [0, 2])
        XCTAssertEqual(channels.takeCompletions(), [], "the hand still holds the first number")

        channels.release(5, [ReleasedLane(lane: 0, from: 0, destination: 0, velocity: 0)],
                         now: 300, reducesMotion: false)
        channels.follow(animator.advance(to: 500))
        XCTAssertEqual(channels.standing(5)?.value, [2, 2])
        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -9, result: .reached)])
    }

    /// The two hands release separately. A later write taking the second number interrupts the one movement.
    func testASecondHandCanStillInterruptTheMovementAfterTheFirstArrives() throws {
        let (channels, animator) = channels()
        channels.hold(5, [
            HeldLane(lane: 0, value: 0, destination: 0),
            HeldLane(lane: 1, value: 0, destination: 0),
        ], defers: true)
        write(channels, to: [2, 2], lanes: [0, 1], completion: -9, at: 0)
        channels.release(5, [ReleasedLane(lane: 0, from: 0, destination: 0, velocity: 0)],
                         now: 0, reducesMotion: false)
        channels.follow(animator.advance(to: 200))
        XCTAssertEqual(channels.takeCompletions(), [], "the second number has not arrived")

        write(channels, to: [2, 4], lanes: [1], completion: -10, at: 220)
        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -9, result: .superseded)])
        channels.release(5, [ReleasedLane(lane: 1, from: 0, destination: 0, velocity: 0)],
                         now: 250, reducesMotion: false)
        channels.follow(animator.advance(to: 450))
        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -10, result: .reached)])
    }
}
