// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// Commands sent through a channel in one turn, before the host has heard any of them, through the real display
/// cycle: each keeps the numbers it named, its own motion and its own waiter - free, and under a hand that waits.
@MainActor
final class CommandsInOneTurnCycleTests: XCTestCase {
    private let bench = LayoutBench()

    private func linear(_ milliseconds: Int64) -> MotionLaw { .eased(.milliseconds(milliseconds), curve: .linear) }

    /// A layout on `table` whose hand moves both of its numbers, a hundred points a unit, and waits for a
    /// program's write of a number it holds.
    private func layout(_ table: State<Table>) -> some View {
        let moved = table.projectedValue
        return Layout([0], parameters: moved) { Text("\($0)") } placements: { _, _ in
            [Placement(Rect(x: 0, y: 0, width: 10, height: 10))]
        }
        .interaction(
            .simultaneous([
                Interaction.value(moved.x, gesture: .translation(.horizontal, unit: .points(100))).range(0...4),
                Interaction.value(moved.y, gesture: .translation(.vertical, unit: .points(100))).range(0...4),
            ])
            .programWrites(.deferLatest))
        .motionLaw(linear(320), for: moved)
    }

    private func mounted() throws -> (table: State<Table>, x: MotionChannel<Double>, y: MotionChannel<Double>) {
        let table = State(wrappedValue: Table())
        bench.laid { self.layout(table).node }
        return (
            table, try XCTUnwrap(table.projectedValue.x.motionChannel),
            try XCTUnwrap(table.projectedValue.y.motionChannel))
    }

    /// TWO COMMANDS OF ONE TURN, OF TWO NUMBERS, KEEP THEIR OWN MOTIONS AND THEIR OWN WAITERS: the quicker arrives
    /// and is answered while the slower is still on its way.
    func testTwoCommandsOfOneTurnKeepTheirOwnMotionsAndWaiters() throws {
        let (_, x, y) = try mounted()

        let quick = try x.move(to: 2, linear(96))
        let slow = try y.move(to: 2, linear(640))
        bench.frames(10)

        XCTAssertEqual(quick.resultSoFar, .reached, "the quicker one, under its own motion")
        XCTAssertNil(slow.resultSoFar, "the slower one goes on")
        let lanes = try XCTUnwrap(bench.standing).value
        XCTAssertEqual(lanes[0], 2)
        XCTAssertTrue(lanes[1] > 0.2 && lanes[1] < 1, "a quarter of its 640 milliseconds on: \(lanes[1])")

        bench.frames(40)
        XCTAssertEqual(slow.resultSoFar, .reached)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value, [2, 2])
    }

    /// A CHANGE WAITS FOR A WRITE A HAND HOLDS BACK: past its window for a layout pass, until the hand let go and the
    /// movement that set out then arrived.
    func testAChangeWaitsForAWriteAHandHoldsBack() throws {
        let (table, panel) = (State(wrappedValue: Table()), Control<Stack>())
        bench.laid { VStack { self.layout(table) }.control(panel).node }
        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: 30, y: 30))

        let change = try panel.presentationChange { table.wrappedValue.x = 3 }
        bench.frames(6)
        XCTAssertEqual(change.answered.applied, true)
        XCTAssertNil(change.answered.settled, "the number stands under the hand")

        bench.hand(.ended)
        bench.displayed(atMost: 4)
        XCTAssertNil(change.answered.settled, "on its way since the hand let go")
        bench.displayed(atMost: 40)
        XCTAssertEqual(change.answered.settled, .settled)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value[0], 3)
    }

    /// A PLAIN WRITE AND A COMMAND OF ONE TURN CROSS APART, whichever came first: the number written travels under
    /// the state's own motion, and the number commanded under the command's.
    func testAPlainWriteAndACommandOfOneTurnCrossApart() throws {
        for writesFirst in [true, false] {
            let (table, x, _) = try mounted()

            if writesFirst { table.wrappedValue.y = 2 }
            let quick = try x.move(to: 2, linear(96))
            if !writesFirst { table.wrappedValue.y = 2 }
            bench.frames(10)

            XCTAssertEqual(quick.resultSoFar, .reached, "under its own motion, write first: \(writesFirst)")
            let lanes = try XCTUnwrap(bench.standing).value
            XCTAssertEqual(lanes[0], 2, "write first: \(writesFirst)")
            XCTAssertTrue(lanes[1] > 0.5 && lanes[1] < 1.5, "half the state's 320 milliseconds on: \(lanes[1])")
        }
    }

    /// EVERY MOVEMENT ALIVE ENDS DETACHED AS THE CHANNEL CLOSES: two of two numbers, and the view showing the
    /// state gone.
    func testEveryMovementAliveEndsDetachedAsTheChannelCloses() throws {
        let table = State(wrappedValue: Table())
        let shown = State(wrappedValue: true)
        bench.laid { shown.wrappedValue ? self.layout(table).node : VStack {}.node }
        let x = try XCTUnwrap(table.projectedValue.x.motionChannel)
        let y = try XCTUnwrap(table.projectedValue.y.motionChannel)
        let (first, second) = (try x.move(to: 2, linear(640)), try y.move(to: 2, linear(640)))
        bench.frames(4)

        shown.wrappedValue = false
        bench.render()
        bench.cycle()

        XCTAssertEqual(first.resultSoFar, .detached, "the earlier movement was left waiting")
        XCTAssertEqual(second.resultSoFar, .detached)
    }

    /// A PLAIN WRITE AND THEN A STOP, IN ONE TURN, ARE HEARD IN THEIR ORDER: the write takes the movement under
    /// way - `.superseded` - before the stop comes, and nothing travels on.
    func testAPlainWriteThenAStopOfOneTurnAreHeardInTheirOrder() throws {
        let (table, x, _) = try mounted()
        let run = try x.move(to: 2, linear(320))
        bench.frames(5)

        table.wrappedValue.x = 3
        try x.stop()
        bench.cycle()

        XCTAssertEqual(run.resultSoFar, .superseded, "the write took it before the stop came")
        let stood = try XCTUnwrap(bench.standing).value[0]
        XCTAssertEqual(table.wrappedValue.x, stood, "the state stands where it was stopped")
        bench.frames(10)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value[0], stood, "and nothing travels on")
    }

    /// A STOP, AND IN THE SAME TURN A MOVEMENT TO WHERE IT STOPPED: the movement stopped hears `.stopped`, and the
    /// new one is there already.
    func testAStopThenAMovementToWhereItStopped() throws {
        let (table, x, _) = try mounted()
        let run = try x.move(to: 2, linear(320))
        bench.frames(10)

        try x.stop()
        let stood = table.wrappedValue.x
        XCTAssertTrue(stood > 0.5 && stood < 1.5, "stopped mid-way: \(stood)")
        let again = try x.move(to: stood)
        bench.cycle()

        XCTAssertEqual(run.resultSoFar, .stopped)
        XCTAssertEqual(again.resultSoFar, .reached)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value[0], stood)
    }

    /// UNDER A HAND THAT WAITS, THREE COMMANDS OF ONE TURN: the first of a number ends `.superseded` as a later
    /// one of that number comes, once; let go, the later one is put there at once under its `.none`, and the
    /// other number sets out under its own long motion and is answered as it arrives.
    func testCommandsOfOneTurnUnderAHandThatWaits() throws {
        let (table, x, y) = try mounted()
        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: 30, y: 30))

        let first = try x.move(to: 3, linear(320))
        let slow = try y.move(to: 3, linear(640))
        let last = try x.move(to: 2, .none)
        bench.cycle()

        XCTAssertEqual(first.resultSoFar, .superseded, "a later command of its number took it")
        XCTAssertNil(slow.resultSoFar, "waits for the hand")
        XCTAssertNil(last.resultSoFar, "waits for the hand")
        XCTAssertEqual([table.wrappedValue.x, table.wrappedValue.y], [2, 3], "the state is going where it was sent")
        XCTAssertEqual(try XCTUnwrap(bench.standing).value[0], 0.3, accuracy: 0.000_1, "under the hand still")

        bench.hand(.ended)
        XCTAssertEqual(last.resultSoFar, .reached, "put there as the hand let go")
        XCTAssertEqual(try XCTUnwrap(bench.standing).value[0], 2)

        bench.frames(19)
        let half = try XCTUnwrap(bench.standing).value[1]
        XCTAssertTrue(half > 0.6 && half < 2.7, "half its 640 milliseconds on, between where it was held and 3: \(half)")
        XCTAssertNil(slow.resultSoFar, "on its way")

        bench.frames(30)
        XCTAssertEqual(slow.resultSoFar, .reached)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value, [2, 3])
    }

    /// A CHANGE OF TWO NUMBERS WAITS FOR EACH A HAND HOLDS BACK: for the way of one though the other, free, arrived first;
    /// for the second hand though the first let go; and for a write that took a held one's place no longer.
    func testAChangeWaitsForEveryNumberAHandHoldsBack() throws {
        for held in [[0], [0, 1]] {
            let bench = LayoutBench()
            let (table, panel) = (State(wrappedValue: Table()), Control<Stack>())
            bench.mounted {
                VStack {
                    Text("Moving")
                        .translationX(table.projectedValue.x).translationY(table.projectedValue.y).id("moving")
                }
                .motionLaw(self.linear(320), for: table.projectedValue)
                .control(panel)
                .node
            }
            let runtime = try XCTUnwrap(bench.runtime)
            let moving = try XCTUnwrap(runtime.tree.root?.first(id: .named("moving")))
            let state = try XCTUnwrap(moving.driven[VisualElementContract.translationX.token]?.state)
            let channels = runtime.stateChannels
            func letGo(_ lane: Int) -> Bool {
                channels.release(
                    state, [ReleasedLane(lane: lane, from: 0, destination: 0, velocity: 0)], now: bench.clock.time,
                    reducesMotion: false)
            }
            for lane in held {
                XCTAssertTrue(channels.hold(state, [HeldLane(lane: lane, value: 0, destination: 0)], defers: true))
            }

            let change = try panel.presentationChange { table.wrappedValue = Table(x: 3, y: 2) }
            bench.frames(40)
            XCTAssertNil(change.answered.settled, "\(held): a number still waits for its hand")
            if held == [0, 1] {
                XCTAssertTrue(letGo(1))
                bench.frames(40)
                XCTAssertNil(change.answered.settled, "the other hand holds on")
            }

            XCTAssertTrue(letGo(0))
            bench.frames(4)
            XCTAssertNil(change.answered.settled, "\(held): on its way")
            bench.frames(40)
            XCTAssertEqual(change.answered.settled, .settled, "\(held)")
        }
    }

    /// A WRITE THAT TAKES THE PLACE OF ONE A HAND HOLDS BACK INTERRUPTS THE CHANGE THAT WAITED FOR IT, as one cutting a run
    /// short does: the later movement is not the change's.
    func testAChangeWhoseHeldNumberIsSentElsewhereIsInterrupted() throws {
        let (table, panel) = (State(wrappedValue: Table()), Control<Stack>())
        bench.mounted {
            VStack { Text("Moving").translationX(table.projectedValue.x).id("moving") }
                .motionLaw(self.linear(320), for: table.projectedValue)
                .control(panel)
                .node
        }
        let runtime = try XCTUnwrap(bench.runtime)
        let moving = try XCTUnwrap(runtime.tree.root?.first(id: .named("moving")))
        let state = try XCTUnwrap(moving.driven[VisualElementContract.translationX.token]?.state)
        XCTAssertTrue(runtime.stateChannels.hold(state, [HeldLane(lane: 0, value: 0, destination: 0)], defers: true))

        let change = try panel.presentationChange { table.wrappedValue.x = 3 }
        bench.frames(10)
        XCTAssertNil(change.answered.settled, "it waits for the hand")
        table.wrappedValue.x = 1
        bench.frames(10)
        XCTAssertEqual(change.answered.settled, .interrupted, "sent elsewhere under the hand")
    }

    /// ANOTHER NUMBER'S MOVEMENT CUT SHORT INTERRUPTS NO CHANGE IT IS NO PART OF: the number the change sent goes on, and the
    /// change is settled once its layout rests.
    func testAnotherNumbersMovementInterruptsNoChange() throws {
        let (table, panel) = (State(wrappedValue: Table()), Control<Stack>())
        bench.laid { VStack { self.layout(table) }.control(panel).node }
        let x = try XCTUnwrap(table.projectedValue.x.motionChannel)
        let first = try x.move(to: 3, linear(640))
        bench.frames(2)
        bench.render()

        let change = try panel.presentationChange { table.wrappedValue.y = 2 }
        bench.frames(2)
        try x.move(to: 1, linear(96))
        bench.frames(2)
        XCTAssertEqual(first.resultSoFar, .superseded)
        XCTAssertNil(change.answered.settled, "its own number is on its way")

        bench.frames(60)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value, [1, 2])
        XCTAssertEqual(change.answered.settled, .settled, "nothing of the change's was cut short")
    }

    /// TWO WRITES A HAND HOLDS BACK GO ON AS TWO: one cut short later ends its own change alone.
    func testSeparatelyAppliedHeldWritesStaySeparateOnRelease() throws {
        let table = State(wrappedValue: Table())
        let panel = Control<Stack>()
        bench.laid { VStack { self.layout(table) }.control(panel).node }
        let x = try XCTUnwrap(table.projectedValue.x.motionChannel)

        bench.hand(.began)
        bench.hand(.changed, moved: Point(x: 30, y: 30))

        let horizontal = try panel.presentationChange {
            table.wrappedValue.x = 3
        }
        bench.frames(4)
        XCTAssertEqual(horizontal.answered.applied, true)

        let vertical = try panel.presentationChange {
            table.wrappedValue.y = 2
        }
        bench.frames(4)
        XCTAssertEqual(vertical.answered.applied, true)

        bench.hand(.ended)
        bench.frames(2)
        try x.move(to: 1, linear(96))
        bench.frames(40)

        XCTAssertEqual(try XCTUnwrap(bench.standing).value, [1, 2])
        XCTAssertEqual(horizontal.answered.settled, .interrupted)
        XCTAssertEqual(vertical.answered.settled, .settled,
                       "the other write reached its destination")
    }

    /// A RUN CUT SHORT GOES ON FOR THE OTHER NUMBER THE CHANGE SENT: interrupted, and answered only once that one has come.
    func testACutRunKeepsTheOtherNumberOfTheSameChange() throws {
        let table = State(wrappedValue: Table())
        let panel = Control<Stack>()
        bench.laid {
            VStack {
                Layout([0], parameters: table.projectedValue) {
                    Text("\($0)")
                } placements: { _, at in
                    [Placement(Rect(x: at.x * 100, y: at.y * 100,
                                    width: 10, height: 10))]
                }
                .layoutBodies(.none)
            }
            .motionLaw(self.linear(320), for: table.projectedValue)
            .control(panel)
            .node
        }

        let change = try panel.presentationChange {
            table.wrappedValue = Table(x: 3, y: 2)
        }
        bench.frames(4)
        XCTAssertNil(change.answered.settled)

        let x = try XCTUnwrap(table.projectedValue.x.motionChannel)
        try x.stop()
        bench.frames(4)

        let y = try XCTUnwrap(bench.standing).value[1]
        XCTAssertGreaterThan(y, 0)
        XCTAssertLessThan(y, 2)
        XCTAssertNil(change.answered.settled,
                     "the vertical movement the change sent is still running")

        bench.frames(40)
        XCTAssertEqual(try XCTUnwrap(bench.standing).value[1], 2)
        XCTAssertEqual(change.answered.settled, .interrupted)
    }

    /// A CHANGE WAITS FOR THE NUMBERS SHOWN UNDER ITS VIEW: another number of the state, shown beside it alone, is none of its.
    func testAChangeWaitsOnlyForNumbersShownUnderItsPanel() throws {
        let table = State(wrappedValue: Table())
        let panel = Control<Stack>()
        bench.mounted {
            VStack {
                VStack {
                    Text("Inside").translationX(table.projectedValue.x)
                }
                .control(panel)

                Text("Outside").translationY(table.projectedValue.y)
            }
            .motionLaw(self.linear(320), for: table.projectedValue)
            .node
        }

        let change = try panel.presentationChange {
            table.wrappedValue.y = 2
        }
        bench.frames(4)

        XCTAssertEqual(bench.runtime?.stateChannels.isActive, true)
        XCTAssertEqual(change.answered.settled, .settled,
                       "only the sibling shows the moving number")
        bench.frames(40)
    }

    /// A NUMBER SENT ON IN THE TURN OF THE CHANGE INTERRUPTS IT ONLY WHERE ITS VIEW SHOWS THAT NUMBER.
    func testANumberSentOnOutsideItsPanelInterruptsNoChange() throws {
        let table = State(wrappedValue: Table())
        let panel = Control<Stack>()
        bench.mounted {
            VStack {
                VStack { Text("Inside").translationX(table.projectedValue.x) }.control(panel)
                Text("Outside").translationY(table.projectedValue.y)
            }
            .motionLaw(self.linear(320), for: table.projectedValue)
            .node
        }

        let change = try panel.presentationChange { table.wrappedValue = Table(x: 3, y: 2) }
        table.wrappedValue.y = 4
        bench.frames(4)
        XCTAssertNil(change.answered.settled, "its own number is on its way")
        bench.frames(40)
        XCTAssertEqual(change.answered.settled, .settled, "the number sent on is shown beside its view alone")
    }

    /// A CHANGE A HANDLER OF THE RENDER MAKES WAITS FOR ITS OWN MOVEMENT, though its writes cross only after the render that carries
    /// it: a panel opened as a selection changes.
    func testAChangeMadeByAHandlerOfTheRenderWaitsForItsRun() throws {
        let selected = State(wrappedValue: false)
        let shift = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        var made: PresentationChange?

        bench.mounted {
            VStack {
                Text("panel").translationX(shift.projectedValue)
            }
            .control(panel)
            .motionLaw(.eased(.milliseconds(640), curve: .linear),
                       for: shift.projectedValue)
            .onChanged(selected.wrappedValue) {
                made = try panel.presentationChange {
                    shift.wrappedValue = 100
                }
            }
            .node
        }

        selected.wrappedValue = true
        bench.frames(5)
        let change = try XCTUnwrap(made)
        XCTAssertEqual(change.answered.applied, true)
        XCTAssertEqual(bench.runtime?.stateChannels.isActive, true)
        XCTAssertNil(change.answered.settled,
                     "the handler's own movement is still running")

        bench.frames(60)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A CHANGE WATCHES THE NUMBERS ITS VIEW SHOWS ONCE ITS PATCH IS APPLIED: those of a view it brings, and none of a view it takes
    /// away, though another view beside shows them all along.
    func testAChangeUsesTheConsumersItsPatchLeavesInThePanel() throws {
        for opening in [true, false] {
                let visible = State(wrappedValue: !opening)
            let shift = State(wrappedValue: 0.0)
            let panel = Control<Stack>()

            bench.mounted {
                VStack {
                    VStack {
                        Text("panel")
                        if visible.wrappedValue {
                            Text("follower")
                                .translationX(shift.projectedValue)
                                .id("follower")
                        }
                    }
                    .control(panel)
                    Text("beside").translationX(shift.projectedValue)
                }
                .motionLaw(.eased(.milliseconds(640), curve: .linear),
                           for: shift.projectedValue)
                .node
            }

            let change = try panel.presentationChange {
                visible.wrappedValue = opening
                shift.wrappedValue = 100
            }
            bench.frames(6)

            XCTAssertEqual(bench.runtime?.stateChannels.isActive, true)
            if opening {
                let child = try XCTUnwrap(
                    bench.runtime?.tree.root?.first(id: .named("follower")))
                let x = try XCTUnwrap(child.number(.translationX))
                XCTAssertGreaterThan(x, 0)
                XCTAssertLessThan(x, 100)
                XCTAssertNil(change.answered.settled,
                             "the follower the change brought is traveling")
            } else {
                XCTAssertEqual(change.answered.settled, .settled,
                               "only the sibling still shows the number")
            }

            bench.frames(60)
            XCTAssertEqual(change.answered.settled, .settled)
        }
    }

    /// A CHANGE MADE AS ITS PANEL IS CREATED FINDS THE PANEL its render brings, and waits for what it sent under it.
    func testAChangeMadeAsItsPanelIsCreatedFindsThePanel() throws {
        let shown = State(wrappedValue: false)
        let shift = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        var made: PresentationChange?

        bench.mounted {
            VStack {
                Text("Page")
                if shown.wrappedValue {
                    VStack {
                        Text("Panel").translationX(shift.projectedValue)
                    }
                    .control(panel)
                    .id("new-panel")
                    .onCreated {
                        made = try panel.presentationChange {
                            shift.wrappedValue = 100
                        }
                    }
                }
            }
            .motionLaw(.eased(.milliseconds(640), curve: .linear),
                       for: shift.projectedValue)
            .node
        }

        shown.wrappedValue = true
        bench.frames(5)
        let change = try XCTUnwrap(made)

        XCTAssertNotNil(bench.runtime?.tree.root?.first(
            id: .named("new-panel")))
        XCTAssertEqual(bench.runtime?.stateChannels.isActive, true)
        XCTAssertEqual(change.answered.applied, true,
                       "the handler saw the panel this render brought")
        XCTAssertNil(change.answered.settled,
                     "the panel it brought is moving")

        bench.frames(60)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// WHAT A LATER PATCH TAKES AWAY BEFORE ITS MOVEMENT ENDS INTERRUPTS THE CHANGE, though a view beside the panel shows the same
    /// state on.
    func testALaterRemovalEndsThePanelsSharedMovement() throws {
        let visible = State(wrappedValue: true)
        let shift = State(wrappedValue: 0.0)
        let panel = Control<Stack>()

        bench.mounted {
            VStack {
                VStack {
                    Text("Panel")
                    if visible.wrappedValue {
                        Text("Follower")
                            .translationX(shift.projectedValue)
                            .id("follower")
                    }
                }
                .control(panel)
                Text("Beside").translationX(shift.projectedValue)
            }
            .motionLaw(.eased(.milliseconds(640), curve: .linear),
                       for: shift.projectedValue)
            .node
        }

        let change = try panel.presentationChange {
            shift.wrappedValue = 100
        }
        bench.frames(5)
        XCTAssertNil(change.answered.settled)

        visible.wrappedValue = false
        bench.frames(5)

        XCTAssertNil(bench.runtime?.tree.root?.first(
            id: .named("follower")))
        XCTAssertEqual(bench.runtime?.stateChannels.isActive, true)
        XCTAssertEqual(change.answered.settled, .interrupted,
                       "the panel lost its last moving view")

        bench.frames(60)
        XCTAssertEqual(change.answered.settled, .interrupted)
    }

    /// A CHANGE WAITS FOR THE CROSSING THAT CARRIES WHAT IT SENT, not for an earlier command of the same handler that sent the same
    /// number: put at a starting point first, or on its way elsewhere.
    func testAHandlerStartsItsChangeAfterAnEarlierCommand() throws {
        for snap in [true, false] {
            let bench = LayoutBench()
            let selected = State(wrappedValue: false)
            let shift = State(wrappedValue: 0.0)
            let panel = Control<Stack>()
            var made: PresentationChange?

            bench.mounted {
                VStack {
                    Text("Panel").translationX(shift.projectedValue)
                }
                .control(panel)
                .motionLaw(.eased(.milliseconds(640), curve: .linear),
                           for: shift.projectedValue)
                .onChanged(selected.wrappedValue) {
                    let channel = try XCTUnwrap(
                        shift.projectedValue.motionChannel)
                    try channel.move(
                        to: -100,
                        snap ? MotionLaw.none
                             : .eased(.milliseconds(320), curve: .linear))
                    made = try panel.presentationChange {
                        shift.wrappedValue = 100
                    }
                }
                .node
            }

            selected.wrappedValue = true
            bench.frames(5)
            let change = try XCTUnwrap(made)

            XCTAssertEqual(bench.runtime?.stateChannels.isActive, true)
            XCTAssertNil(change.answered.settled,
                         "the later crossing owns the change, snap: \(snap)")

            bench.frames(60)
            XCTAssertEqual(change.answered.settled, .settled)
        }
    }

    /// A CHANGE MADE AT A VIEW THE SAME RENDER REPLACES IS NOT ITS REPLACEMENT'S: the view never reached the host.
    func testAChangeOnAnUnmountedPanelDoesNotFindItsReplacement() throws {
        let stage = State(wrappedValue: 0)
        let panel = Control<Stack>()
        var made: PresentationChange?

        bench.mounted {
            VStack {
                Text("Page")
                if stage.wrappedValue == 1 {
                    VStack { Text("Starting") }
                        .control(panel)
                        .id("slot")
                        .onCreated {
                            made = try panel.presentationChange {
                                stage.wrappedValue = 2
                            }
                        }
                } else if stage.wrappedValue == 2 {
                    ZStack { Text("Ready") }.id("slot")
                }
            }.node
        }

        stage.wrappedValue = 1
        bench.frames(5)
        let change = try XCTUnwrap(made)
        let slot = try XCTUnwrap(
            bench.runtime?.tree.root?.first(id: .named("slot")))

        XCTAssertEqual(slot.type, .zStack)
        XCTAssertEqual(change.answered.applied, false,
                       "the panel never reached the host")
        XCTAssertEqual(change.answered.settled, .notPresented)
    }
}

extension CommandsInOneTurnCycleTests {
    /// UNDER A HAND THAT WAITS, A MOVEMENT OF TWO NUMBERS IS ANSWERED AS A LATER COMMAND TAKES ONE OF THEM: at
    /// once, as on free numbers - `.superseded` by a movement, `.stopped` by a stop - and the number it keeps
    /// travels on where it was sent, with nobody left to answer.
    func testAMovementOfTwoNumbersIsAnsweredAsOneIsTakenUnderAHand() throws {
        for stops in [false, true] {
            let table = State(wrappedValue: Table())
            bench.laid { self.layout(table).node }
            let whole = try XCTUnwrap(table.projectedValue.motionChannel)
            let x = try XCTUnwrap(table.projectedValue.x.motionChannel)
            bench.hand(.began)
            bench.hand(.changed, moved: Point(x: 30, y: 30))

            let both = try whole.move(to: Table(x: 3, y: 3), linear(320))
            bench.cycle()
            XCTAssertNil(both.resultSoFar, "waits for the hand, stops: \(stops)")

            if stops { try x.stop() } else { try x.move(to: 1, linear(320)) }
            bench.cycle()
            XCTAssertEqual(both.resultSoFar, stops ? .stopped : .superseded, "answered as one of its numbers was taken")

            bench.hand(.ended)
            bench.frames(40)
            XCTAssertEqual(both.resultSoFar, stops ? .stopped : .superseded, "answered once, stops: \(stops)")
            XCTAssertEqual(try XCTUnwrap(bench.standing).value[1], 3, "the number it kept went where it was sent")
        }
    }
}

/// The parameters of the layout under test: two numbers the host animates.
private struct Table: LayoutParameters {
    var x = 0.0
    var y = 0.0

    static var axes: [WritableKeyPath<Table, Double>] { [\.x, \.y] }
}
