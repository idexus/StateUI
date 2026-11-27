// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// One state channel per host-carried state: every control tied to the state
/// stands at its value, a retarget keeps the velocity, a landing writes the
/// exact destination and a waiter hears once.
@MainActor
final class StateChannelsTests: XCTestCase {
    @MainActor
    func testOneStateNumberOwnsOneChannelAcrossControls() throws {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 7, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(7)
        let standing = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(200)),
            completion: nil,
            stopped: 0)
        let carried = HostBoundary.value(of: standing)

        _ = channels.standingValue(
            for: attachment, from: carried, now: 0, reducesMotion: false)
        _ = channels.standingValue(
            for: attachment, from: carried, now: 0, reducesMotion: false)
        XCTAssertEqual(channels.takeOutputs().count, 1, "the second wearer reuses the channel")

        channels.follow(animator.advance(to: 100))
        let frame = try XCTUnwrap(channels.takeOutputs().last)

        XCTAssertEqual(frame.state, 7)
        XCTAssertEqual(frame.standing.value[0], 0.875, accuracy: 0.000_001)
        XCTAssertEqual(frame.reported, .frame)
    }

    @MainActor
    func testRetargetingCarriesTheCurrentVelocityIntoTheNewMotion() throws {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 9, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(9)
        let first = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(200)),
            completion: nil,
            stopped: 0)
        _ = channels.standingValue(
            for: attachment,
            from: HostBoundary.value(of: first),
            now: 0,
            reducesMotion: false)
        _ = channels.takeOutputs()

        let second = HostChannelLanes(
            value: [0],
            destination: [0.2],
            velocity: [0],
            law: .eased(.milliseconds(200), curve: .linear),
            completion: nil,
            stopped: 0)
        channels.receive(
            HostStateChange(
                state: 9,
                changed: 1 << 1,
                value: HostBoundary.value(of: second)),
            now: 100,
            reducesMotion: false)

        let aimed = try XCTUnwrap(channels.takeOutputs().last)
        XCTAssertEqual(aimed.standing.value[0], 0.875, accuracy: 0.000_001)
        XCTAssertEqual(aimed.standing.velocity[0], 3.75, accuracy: 0.01)

        channels.follow(animator.advance(to: 101))
        let next = try XCTUnwrap(channels.takeOutputs().last)
        XCTAssertGreaterThan(next.standing.value[0], aimed.standing.value[0])
    }

    @MainActor
    func testACompletedMotionReportsItsExactDestinationOnce() throws {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 11, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(11)
        let standing = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(100), curve: .linear),
            completion: -23,
            stopped: 0)
        _ = channels.standingValue(
            for: attachment,
            from: HostBoundary.value(of: standing),
            now: 0,
            reducesMotion: false)
        _ = channels.takeOutputs()

        channels.follow(animator.advance(to: 100))
        let landed = try XCTUnwrap(channels.takeOutputs().last)

        XCTAssertEqual(landed.standing.value, [1])
        XCTAssertEqual(landed.standing.velocity, [0])
        XCTAssertEqual(landed.reported, .position)
        XCTAssertEqual(
            channels.takeCompletions(),
            [StateChannelCompletion(id: -23, result: .animated)])

        channels.follow(animator.advance(to: 200))
        XCTAssertTrue(channels.takeOutputs().isEmpty)
        XCTAssertTrue(channels.takeCompletions().isEmpty)
    }

    @MainActor
    func testEnablingReducedMotionLandsAnActiveRunAndItsWaiter() throws {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 12, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(12)
        let standing = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(200), curve: .linear),
            completion: -29,
            stopped: 0)
        _ = channels.standingValue(
            for: attachment,
            from: HostBoundary.value(of: standing),
            now: 0,
            reducesMotion: false)
        _ = channels.takeOutputs()

        channels.follow(animator.advance(to: 50, reducesMotion: true), reducedMotion: true)
        let landed = try XCTUnwrap(channels.takeOutputs().last)

        XCTAssertEqual(landed.standing.value, [1])
        XCTAssertEqual(landed.standing.destination, [1])
        XCTAssertEqual(landed.standing.velocity, [0])
        XCTAssertEqual(landed.reported, .position)
        XCTAssertEqual(
            channels.takeCompletions(),
            [StateChannelCompletion(id: -29, result: .immediate(.reducedMotion))])
        XCTAssertFalse(channels.isActive)
    }

    @MainActor
    func testAUserTakesAnActiveRunAtItsOwnPosition() throws {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 13, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(13)
        let standing = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(200)),
            completion: -31,
            stopped: 0)
        _ = channels.standingValue(
            for: attachment,
            from: HostBoundary.value(of: standing),
            now: 0,
            reducesMotion: false)
        _ = channels.takeOutputs()

        XCTAssertTrue(channels.take([0.4], through: attachment))
        let taken = try XCTUnwrap(channels.takeOutputs().last)

        XCTAssertEqual(taken.standing.value, [0.4])
        XCTAssertEqual(taken.standing.destination, [0.4])
        XCTAssertEqual(taken.standing.velocity, [0])
        XCTAssertEqual(taken.reported, .position)
        XCTAssertFalse(channels.isActive)
        XCTAssertEqual(
            channels.takeCompletions(),
            [StateChannelCompletion(id: -31, result: .superseded)])
    }

    @MainActor
    func testAnOutputOnlyBindingCannotTakeItsChannel() {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 15, direction: .out, door: .animated, laneKind: .number)
        channels.attach(15)
        let standing = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(200), curve: .linear),
            completion: nil,
            stopped: 0)
        _ = channels.standingValue(
            for: attachment,
            from: HostBoundary.value(of: standing),
            now: 0,
            reducesMotion: false)
        _ = channels.takeOutputs()

        XCTAssertFalse(channels.take([0.4], through: attachment))
        XCTAssertTrue(channels.isActive)
        XCTAssertTrue(channels.takeOutputs().isEmpty)
    }

    @MainActor
    func testAStateSnapCancelsItsWaiterOnceWithoutRebookingIt() throws {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 17, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(17)
        let moving = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(100), curve: .linear),
            completion: -41,
            stopped: 0)
        _ = channels.standingValue(
            for: attachment,
            from: HostBoundary.value(of: moving),
            now: 0,
            reducesMotion: false)
        _ = channels.takeOutputs()

        let snapped = HostChannelLanes(
            value: [0.25],
            destination: [0.25],
            velocity: [0],
            law: moving.law,
            completion: -41,
            stopped: 0)
        channels.receive(
            HostStateChange(
                state: 17,
                changed: 0b11,
                value: HostBoundary.value(of: snapped)),
            now: 50,
            reducesMotion: false)

        let applied = try XCTUnwrap(channels.takeOutputs().last)
        XCTAssertEqual(applied.standing.value, [0.25])
        XCTAssertEqual(applied.standing.destination, [0.25])
        XCTAssertEqual(applied.standing.velocity, [0])
        XCTAssertEqual(applied.reported, .position)
        XCTAssertFalse(channels.isActive)
        XCTAssertEqual(
            channels.takeCompletions(),
            [StateChannelCompletion(id: -41, result: .superseded)])

        channels.follow(animator.advance(to: 200))
        XCTAssertTrue(channels.takeOutputs().isEmpty)
        XCTAssertTrue(channels.takeCompletions().isEmpty)
    }

    @MainActor
    func testAnAwaitedRetargetOwnsItsNewCompletion() {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 19, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(19)
        let first = HostChannelLanes(
            value: [0],
            destination: [1],
            velocity: [0],
            law: .eased(.milliseconds(100), curve: .linear),
            completion: -41,
            stopped: 0)
        _ = channels.standingValue(
            for: attachment,
            from: HostBoundary.value(of: first),
            now: 0,
            reducesMotion: false)
        _ = channels.takeOutputs()

        let second = HostChannelLanes(
            value: [0],
            destination: [0.25],
            velocity: [0],
            law: .eased(.milliseconds(100), curve: .linear),
            completion: -42,
            stopped: 0)
        channels.receive(
            HostStateChange(
                state: 19,
                changed: (1 << 1) | (1 << 6),
                value: HostBoundary.value(of: second)),
            now: 50,
            reducesMotion: false)

        XCTAssertEqual(
            channels.takeCompletions(),
            [StateChannelCompletion(id: -41, result: .superseded)])

        channels.follow(animator.advance(to: 150))
        XCTAssertEqual(
            channels.takeCompletions(),
            [StateChannelCompletion(id: -42, result: .animated)])
    }

    /// One state is one channel however many controls wear it: it stays while any of them does, and goes when
    /// the last one leaves.
    @MainActor
    func testAChannelGoesWhenTheLastControlWearingItLeaves() {
        let runtime = HostRuntime.still()
        runtime.tree.apply(Self.labels(["a", "b"]), complete: true)
        Self.open(Self.worn, in: runtime, from: 1, to: 1)
        XCTAssertEqual(runtime.stateChannels.count, 1)

        runtime.tree.apply(Self.labels(["b"]), complete: false)
        XCTAssertEqual(runtime.stateChannels.count, 1, "the other label still wears it")

        runtime.tree.apply(Self.labels([]), complete: false)
        XCTAssertEqual(runtime.stateChannels.count, 0, "the last one took it with it")
    }

    /// A channel still moving when its last consumer leaves goes at once, its run with it, and says nothing: the
    /// core counted the same consumers and answers whoever awaited the movement.
    @MainActor
    func testAMovingChannelWhoseLastConsumerLeftGoesAtOnce() {
        let runtime = HostRuntime.still()
        runtime.tree.apply(Self.labels(["a"]), complete: true)
        Self.open(Self.worn, in: runtime, from: 0, to: 1, completion: -7)
        XCTAssertTrue(runtime.stateChannels.isActive)

        runtime.tree.apply(Self.labels([]), complete: false)

        XCTAssertEqual(runtime.stateChannels.count, 0, "no consumer, no channel")
        XCTAssertFalse(runtime.animator.isMoving, "and nothing left moving for it")
        XCTAssertEqual(runtime.stateChannels.takeCompletions(), [], "the waiter is the core's to answer")
    }

    /// A consumer that leaves one element for another in the same patch keeps the channel: it goes on from where it
    /// stands, and its waiter still waits.
    @MainActor
    func testAConsumerSwappedInOnePatchKeepsTheChannel() throws {
        let runtime = HostRuntime.still()
        runtime.tree.apply(Self.labels(["a"]), complete: true)
        Self.open(Self.worn, in: runtime, from: 0, to: 1, completion: -8)
        runtime.stateChannels.follow(runtime.animator.advance(to: 100))
        _ = runtime.stateChannels.takeOutputs()

        runtime.tree.apply(Self.labels(["b"]), complete: false)

        XCTAssertEqual(runtime.stateChannels.count, 1, "the same channel")
        XCTAssertTrue(runtime.stateChannels.isActive, "still on its way")
        runtime.stateChannels.follow(runtime.animator.advance(to: 200))
        XCTAssertEqual(runtime.stateChannels.takeCompletions(), [StateChannelCompletion(id: -8, result: .animated)])
    }

    /// A value read for a state no consumer holds opens no channel: it is the state's own.
    @MainActor
    func testAStateWithNoConsumerHasNoChannel() {
        let channels = StateChannels(animator: Animator())
        let attachment = HostStateAttachment(state: 41, direction: .inOut, door: .animated, laneKind: .number)
        let standing = HostChannelLanes(
            value: [0], destination: [1], velocity: [0], law: .eased(.milliseconds(200), curve: .linear),
            completion: nil, stopped: 0)

        let shown = channels.standingValue(for: attachment, from: HostBoundary.value(of: standing), now: 0,
            reducesMotion: false)

        XCTAssertEqual(shown, HostBoundary.value(of: standing))
        XCTAssertEqual(channels.count, 0)
        XCTAssertFalse(channels.isActive)
    }

    /// WHY A MOVEMENT WAS PUT AT ITS DESTINATION AT ONCE is said to its waiter: there already, a motion that does not
    /// animate, less motion asked for.
    @MainActor
    func testAnImmediateArrivalSaysWhy() {
        let channels = StateChannels(animator: Animator())
        let attachment = HostStateAttachment(state: 43, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(43)
        let standing = HostChannelLanes(
            value: [0], destination: [0], velocity: [0], law: .eased(.milliseconds(200), curve: .linear),
            completion: nil, stopped: 0)
        _ = channels.standingValue(for: attachment, from: HostBoundary.value(of: standing), now: 0,
            reducesMotion: false)

        func send(to destination: Double, _ law: MotionLaw, waiter: Int, reducesMotion: Bool = false) -> [StateChannelCompletion] {
            let standing = HostChannelLanes(
                value: [0], destination: [destination], velocity: [0], law: law, completion: waiter, stopped: 0)
            channels.receive(
                HostStateChange(state: 43, changed: (1 << 1) | (1 << 6), value: HostBoundary.value(of: standing)),
                now: 10, reducesMotion: reducesMotion)
            return channels.takeCompletions()
        }
        let eased = MotionLaw.eased(.milliseconds(200), curve: .linear)

        XCTAssertEqual(send(to: 0, eased, waiter: -1), [StateChannelCompletion(id: -1, result: .immediate(.alreadyAtDestination))])
        XCTAssertEqual(send(to: 1, .none, waiter: -2), [StateChannelCompletion(id: -2, result: .immediate(.motionDisabled))])
        XCTAssertEqual(
            send(to: 2, eased, waiter: -3, reducesMotion: true),
            [StateChannelCompletion(id: -3, result: .immediate(.reducedMotion))])
    }

    /// A STOP ANSWERS ITS WAITER STOPPED, and the value stands where the stop found it.
    @MainActor
    func testAStopAnswersItsWaiterStopped() throws {
        let animator = Animator()
        let channels = StateChannels(animator: animator)
        let attachment = HostStateAttachment(state: 45, direction: .inOut, door: .animated, laneKind: .number)
        channels.attach(45)
        let moving = HostChannelLanes(
            value: [0], destination: [1], velocity: [0], law: .eased(.milliseconds(200), curve: .linear),
            completion: -9, stopped: 0)
        _ = channels.standingValue(for: attachment, from: HostBoundary.value(of: moving), now: 0, reducesMotion: false)
        _ = channels.takeOutputs()

        let stopped = HostChannelLanes(
            value: [0], destination: [1], velocity: [0], law: moving.law, completion: -9, stopped: 1)
        channels.receive(
            HostStateChange(state: 45, changed: 1 << 7, value: HostBoundary.value(of: stopped)),
            now: 100, reducesMotion: false)

        XCTAssertEqual(channels.takeCompletions(), [StateChannelCompletion(id: -9, result: .stopped)])
        let stood = try XCTUnwrap(channels.takeOutputs().last)
        XCTAssertEqual(stood.standing.value[0], 0.5, accuracy: 0.000_001)
        XCTAssertEqual(stood.standing.destination, stood.standing.value, "it goes nowhere from there")
        XCTAssertFalse(channels.isActive)
    }

    /// A control whose patch binds none of its properties any more lets go of every state it wore.
    @MainActor
    func testAnEmptyDrivenMapLetsItsStatesGo() throws {
        let runtime = HostRuntime.still()
        var label = HostPatch(id: .named("label"), type: .text)
        label.driven = .replace([
            .opacity: HostStateAttachment(state: Self.worn, direction: .out, door: .animated, laneKind: .number),
            .rotation: HostStateAttachment(state: Self.worn + 1, direction: .out, door: .animated, laneKind: .number),
        ])
        var stack = HostPatch(id: .named("stack"), type: .vStack)
        stack.children = .arranged([label])
        runtime.tree.apply(stack, complete: true)
        Self.open(Self.worn, in: runtime, from: 1, to: 1)
        Self.open(Self.worn + 1, in: runtime, from: 0, to: 0)
        XCTAssertEqual(runtime.stateChannels.count, 2)

        var unbound = HostPatch(id: .named("label"), type: .text)
        unbound.driven = .replace([:])
        stack.children = .changed([unbound])
        runtime.tree.apply(stack, complete: false)

        XCTAssertEqual(try XCTUnwrap(runtime.tree.root?.first(id: .named("label"))).driven, [:])
        XCTAssertEqual(runtime.stateChannels.count, 0)
    }

    /// The state the labels' opacity wears.
    private static let worn: Int32 = 801

    /// Texts under a stack, each wearing `worn` on its opacity.
    private static func labels(_ names: [String]) -> HostPatch {
        var stack = HostPatch(id: .named("stack"), type: .vStack)
        stack.children = .arranged(names.map { name in
            var label = HostPatch(id: .named(name), type: .text)
            label.driven = .replace([.opacity: HostStateAttachment(state: worn, direction: .out, door: .animated, laneKind: .number)])
            return label
        })
        return stack
    }

    /// Opens the channel of `state` on a 200 ms linear movement from `value` to `destination`.
    @MainActor
    private static func open(
        _ state: Int32, in runtime: HostRuntime, from value: Double, to destination: Double, completion: Int? = nil
    ) {
        let standing = HostChannelLanes(
            value: [value], destination: [destination], velocity: [0], law: .eased(.milliseconds(200), curve: .linear),
            completion: completion, stopped: 0)
        _ = runtime.stateChannels.standingValue(
            for: HostStateAttachment(state: state, direction: .out, door: .animated, laneKind: .number),
            from: HostBoundary.value(of: standing),
            now: 0,
            reducesMotion: false)
    }
}
