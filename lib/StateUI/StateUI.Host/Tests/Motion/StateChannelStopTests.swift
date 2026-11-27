// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// A stop the program sends a channel: one that names lanes stops those alone, where the program says they stand,
/// and one that names none stops every lane where it stands.
@MainActor
final class StateChannelStopTests: XCTestCase {
    private let linear = MotionLaw.eased(.milliseconds(200), curve: .linear)

    /// Channels with one state of two lanes at nought, going to `destination` as one run `completion` waits on.
    private func channels(destination: [Double] = [1, 1], completion: Int? = nil) -> (StateChannels, Animator) {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        channels.attach(5)
        let standing = HostChannelLanes(
            value: [0, 0], destination: destination, velocity: [0, 0], motion: linear, completion: completion,
            stopped: 0)
        _ = channels.presentedValue(
            for: HostStateBinding(state: 5, mode: .inOut, kind: .property, laneKind: .number),
            from: HostBoundary.value(of: standing), now: 0, reducesMotion: false)
        _ = channels.takeOutputs()
        _ = channels.takeCompletions()
        return (channels, animator)
    }

    /// The program stops `lanes` at `values` - every lane where it stands, where it names none - at `now`; with
    /// `completion`, a movement it sent in the same breath.
    private func stop(
        _ channels: StateChannels, _ lanes: [Int] = [], at values: [Double] = [0, 0], completion: Int? = nil,
        now: Double
    ) {
        var changed: UInt64 = 1 << 10
        for lane in lanes { changed |= 1 << UInt64(lane) | 1 << UInt64(2 + lane) | 1 << UInt64(4 + lane) }
        if completion != nil { changed |= 1 << 9 }
        let standing = HostChannelLanes(
            value: values, destination: values, velocity: [0, 0], motion: linear, completion: completion, stopped: 1)
        channels.receive(
            HostStateChange(state: 5, changed: changed, value: HostBoundary.value(of: standing)), now: now,
            reducesMotion: false)
    }

    /// A STOP THAT NAMES A LANE STOPS IT ALONE, WHERE THE PROGRAM SAYS IT STANDS: the run it traveled in answers
    /// its waiter `.stopped` once and goes on with the lane it keeps.
    func testAStopThatNamesALaneStopsItAlone() throws {
        let (channels, animator) = channels(completion: -4)
        channels.follow(animator.advance(to: 100))

        stop(channels, [1], at: [0, 0.45], now: 100)

        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -4, outcome: .stopped)])
        let stopped = try XCTUnwrap(channels.standing(5, now: 100))
        XCTAssertEqual(stopped.value[1], 0.45, "where the program says it stands")
        XCTAssertEqual(stopped.destination[1], 0.45, "bound nowhere else")
        XCTAssertEqual(stopped.value[0], 0.5, accuracy: 0.000_001, "the other lane where it had got to")

        channels.follow(animator.advance(to: 150))
        let later = try XCTUnwrap(channels.standing(5))
        XCTAssertEqual(later.value[0], 0.75, accuracy: 0.000_001, "and on its way")
        XCTAssertEqual(later.value[1], 0.45)
        channels.follow(animator.advance(to: 200))
        XCTAssertEqual(channels.takeCompletions(), [], "its waiter was answered once")
    }

    /// A STOP THAT NAMES NO LANE STOPS EVERY LANE WHERE IT STANDS.
    func testAStopThatNamesNoLaneStopsEveryLane() throws {
        let (channels, animator) = channels(completion: -4)
        channels.follow(animator.advance(to: 100))

        stop(channels, now: 100)

        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -4, outcome: .stopped)])
        let stopped = try XCTUnwrap(channels.standing(5, now: 150))
        XCTAssertEqual(stopped.value, [0.5, 0.5])
        XCTAssertEqual(stopped.destination, [0.5, 0.5])
    }

    /// A STOP OF ONE LANE LEAVES ANOTHER UNDER ITS HAND: the hand is not asked to let go of a lane the stop does
    /// not name; a stop of every lane asks it.
    func testAStopOfOneLaneLeavesAnotherUnderItsHand() throws {
        let (channels, _) = channels()
        var asked: [[Int]] = []
        channels.interrupts = { _, lanes in asked.append(lanes) }
        channels.hold(5, [HeldLane(lane: 0, value: 0.3, destination: 0)])

        stop(channels, [1], at: [0, 0.2], now: 0)
        XCTAssertEqual(asked, [], "the hand keeps the lane the stop did not name")
        XCTAssertEqual(channels.held(5), [0])

        stop(channels, now: 0)
        XCTAssertEqual(asked, [[0]], "a stop of everything takes it")
    }

    /// A STOP LETS GO WHAT WAITED UNDER A HAND THAT WAITS: the program's movement of the held lane ends `.stopped`,
    /// the lane stays under the hand, and let go it goes where the hand sends it.
    func testAStopLetsGoWhatWaitedUnderAHandThatWaits() throws {
        let (channels, _) = channels(destination: [0, 0])
        channels.hold(5, [HeldLane(lane: 0, value: 0.5, destination: 0)], defers: true)
        let sent = HostChannelLanes(
            value: [0, 0], destination: [2, 0], velocity: [0, 0], motion: linear, completion: -9, stopped: 0)
        channels.receive(
            HostStateChange(state: 5, changed: 1 << 2 | 1 << 9, value: HostBoundary.value(of: sent)), now: 0,
            reducesMotion: false)
        XCTAssertEqual(channels.standing(5)?.destination[0], 2, "the program's destination waits")

        stop(channels, [0], at: [0.5, 0], now: 0)

        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -9, outcome: .stopped)])
        XCTAssertEqual(channels.held(5), [0], "the hand keeps the lane")
        XCTAssertEqual(channels.standing(5)?.value[0], 0.5)

        channels.release(
            5, [ReleasedLane(lane: 0, from: 0.5, destination: 1, velocity: 0)], now: 0, reducesMotion: false)
        XCTAssertEqual(channels.standing(5)?.destination[0], 1, "let go, it goes where the hand sends it")
    }

    /// A STOP AND THEN A MOVEMENT OF THE SAME LANE, HEARD AS ONE CHANGE: the run that traveled ends `.stopped`, and
    /// the movement sent after the stop sets out from where the lane stopped, its waiter answered as it arrives.
    func testAMovementSentAfterAStopSetsOutAndIsAnswered() throws {
        let (channels, animator) = channels(completion: -4)
        channels.follow(animator.advance(to: 100))

        // Lane 1 stopped at 0.45, then sent to 2: its value named with the stop, bound for 2, a new waiter.
        let sent = HostChannelLanes(
            value: [0, 0.45], destination: [1, 2], velocity: [0, 0], motion: linear, completion: -8, stopped: 1)
        channels.receive(
            HostStateChange(
                state: 5, changed: 1 << 1 | 1 << 3 | 1 << 5 | 1 << 9 | 1 << 10, value: HostBoundary.value(of: sent)),
            now: 100, reducesMotion: false)

        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -4, outcome: .stopped)])
        channels.follow(animator.advance(to: 200))
        XCTAssertEqual(try XCTUnwrap(channels.standing(5)).value[1], 0.45 + 1.55 * 0.5, accuracy: 0.000_001)
        channels.follow(animator.advance(to: 300))
        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -8, outcome: .animated)])
        XCTAssertEqual(channels.standing(5)?.value[1], 2)
    }

    /// A MOVEMENT OF ONE LANE AND A STOP OF ANOTHER, HEARD AS ONE CHANGE: the waiter is the movement's, answered
    /// as its lane arrives - the stop of the other lane does not take it.
    func testAMovementOfOneLaneIsNotAnsweredByAStopOfAnother() throws {
        let (channels, animator) = channels(destination: [0, 1])
        channels.follow(animator.advance(to: 100))

        // Lane 1 stopped where it stands, lane 0 sent to 3 with a waiter.
        let sent = HostChannelLanes(
            value: [0, 0.5], destination: [3, 0.5], velocity: [0, 0], motion: linear, completion: -8, stopped: 1)
        channels.receive(
            HostStateChange(
                state: 5, changed: 1 << 1 | 1 << 3 | 1 << 5 | 1 << 2 | 1 << 9 | 1 << 10,
                value: HostBoundary.value(of: sent)),
            now: 100, reducesMotion: false)

        XCTAssertEqual(channels.takeCompletions(), [], "the movement's waiter heard the other lane's stop")
        channels.follow(animator.advance(to: 300))
        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -8, outcome: .animated)])
        XCTAssertEqual(channels.standing(5)?.value, [3, 0.5])
    }

    /// A MOVEMENT SENT AND STOPPED BEFORE A FRAME PASSED NEVER TRAVELS: the two cross apart and in their order,
    /// so the run the first began ends `.stopped` with the second, where it set out.
    func testAMovementStoppedBeforeAFramePassedEndsStopped() throws {
        let (channels, _) = channels(destination: [1, 0], completion: -7)

        stop(channels, [0], at: [0, 0], now: 0)

        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -7, outcome: .stopped)])
        XCTAssertEqual(channels.standing(5)?.value, [0, 0], "where it set out")
        XCTAssertEqual(channels.standing(5)?.destination, [0, 0], "bound nowhere")
    }
}
