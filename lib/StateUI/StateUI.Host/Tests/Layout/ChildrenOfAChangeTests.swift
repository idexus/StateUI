// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

/// What a presentation change waits for of a layout's children: the way of each it sent, by its description or by a number
/// the layout follows - never the layout whole, nor what somebody else moves.
/// Design: docs/design/host/motion.md#a-change-and-what-it-started
@MainActor
final class ChildrenOfAChangeTests: XCTestCase {
    private let quick = Duration.milliseconds(160)

    /// The row of `scene` in a stack `panel` is pinned on.
    private func watched(
        _ scene: RowScene, _ bodies: LayoutBody, own: LayoutBody? = nil
    ) throws -> (panel: Control<Stack>, bench: RowBench) {
        let panel = Control<Stack>()
        let row = RowLayout(
            items: scene.items.projectedValue, gap: scene.gap.projectedValue, phase: scene.phase.projectedValue,
            bodies: bodies, own: own)
        return (panel, try RowBench(reducesMotion: false) { VStack { row }.control(panel) })
    }

    /// A CHANGE OF A LAYOUT'S VIEWS WAITS FOR THOSE VIEWS, not for parameters somebody else keeps moving.
    func testAChangeOfTheViewsWaitsForNoOtherMovementOfTheParameters() throws {
        let scene = RowScene()
        let panel = Control<Stack>()
        let row = RowLayout(
            items: scene.items.projectedValue, gap: scene.gap.projectedValue, phase: scene.phase.projectedValue,
            bodies: .onChange(response: quick))
        let bench = try RowBench(reducesMotion: false) { VStack { row }.control(panel) }
        let phase = try XCTUnwrap(scene.phase.projectedValue.motionChannel)
        let playing = try phase.move(to: 100, .eased(.seconds(60), curve: .linear))
        bench.frames(4)

        let change = try panel.presentationChange { scene.items.wrappedValue = [2, 1, 0] }
        bench.frames(4)
        XCTAssertNil(change.answered.settled, "its views are on their way")

        bench.frames(100)
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove, "its views stand at their places")
        XCTAssertNil(playing.resultSoFar, "the parameters move on")
        XCTAssertEqual(change.answered.settled, .settled, "the change waits for its views alone")
    }

    /// A LAYOUT OF NO PARAMETERS IS WAITED FOR AS WELL: its children following their places travel to where a change puts
    /// them.
    func testAChangeWaitsForTheChildrenOfALayoutWithNoParameters() throws {
        let items = State(wrappedValue: [0, 1, 2])
        let panel = Control<Stack>()
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                Layout(items.wrappedValue) { Text("\($0)") } placements: { context in
                    context.subviews.indices.map { Placement(Rect(x: Double($0) * 100, y: 0, width: 10, height: 10)) }
                }
                .layoutBodies(.followsLayout(response: .milliseconds(900)))
            }
            .control(panel)
        }
        bench.frames(2)

        let change = try panel.presentationChange { items.wrappedValue = [2, 1, 0] }
        bench.frames(6)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove, "on their way")
        XCTAssertNil(change.answered.settled, "they do not stand yet")

        let back = try panel.presentationChange { items.wrappedValue = [0, 1, 2] }
        bench.frames(6)
        XCTAssertEqual(change.answered.settled, .interrupted, "sent elsewhere")
        XCTAssertNil(back.answered.settled, "on their way back")
        bench.frames(240)
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove)
        XCTAssertEqual(back.answered.settled, .settled)
    }

    /// ANOTHER DESCRIPTION OF A LAYOUT OF NO PARAMETERS INTERRUPTS THE CHANGE BEFORE, whoever wrote it: a plain write sends
    /// its children elsewhere too, and a room that moves them sends them nowhere else.
    func testOnlyAnotherDescriptionSendsTheChildrenOfNoParametersElsewhere() throws {
        for redescribed in [true, false] {
            let items = State(wrappedValue: [0, 1, 2])
            let panel = Control<Stack>()
            let bench = try RowBench(reducesMotion: false) {
                VStack {
                    Layout(items.wrappedValue) { Text("\($0)") } placements: { context in
                        context.subviews.indices.map {
                            Placement(Rect(x: Double($0) * context.bounds.width / 3, y: 0, width: 10, height: 10))
                        }
                    }
                    .layoutBodies(.followsLayout(response: .milliseconds(900)))
                }
                .control(panel)
            }
            bench.frames(2)

            let change = try panel.presentationChange { items.wrappedValue = [2, 1, 0] }
            bench.frames(6)
            XCTAssertNil(change.answered.settled, "on their way")
            let places = bench.placements.map(\.bounds.x)
            if redescribed {
                items.wrappedValue = [0, 1, 2]
            } else {
                bench.layout.reportFrame([0, 0, 330, 200, 0, 0, 0, 0], in: bench.runtime)
            }
            bench.frames(6)
            XCTAssertNotEqual(bench.placements.map(\.bounds.x), places)
            XCTAssertEqual(change.answered.settled, redescribed ? .interrupted : nil, "redescribed: \(redescribed)")
            bench.frames(240)
            XCTAssertEqual(change.answered.settled, redescribed ? .interrupted : .settled, "redescribed: \(redescribed)")
        }
    }

    /// CHILDREN SENT ELSEWHERE AGAIN END THE CHANGE THAT WAITED FOR THEIR FIRST WAY, interrupted as by any movement sent
    /// elsewhere; the change that sent them waits until they rest - with no parameters running at all.
    func testAnotherDescriptionInterruptsTheChangeOfTheOneBefore() throws {
        let scene = RowScene()
        let panel = Control<Stack>()
        let row = RowLayout(
            items: scene.items.projectedValue, gap: scene.gap.projectedValue, phase: scene.phase.projectedValue,
            bodies: .onChange(response: .milliseconds(900)))
        let bench = try RowBench(reducesMotion: false) { VStack { row }.control(panel) }

        let first = try panel.presentationChange { scene.items.wrappedValue = [2, 1, 0] }
        bench.frames(6)
        XCTAssertNil(first.answered.settled, "on their way")
        let second = try panel.presentationChange { scene.items.wrappedValue = [0, 1, 2] }
        bench.frames(6)
        XCTAssertEqual(first.answered.settled, .interrupted, "sent elsewhere")
        XCTAssertNil(second.answered.settled, "on their way back")
        bench.frames(240)
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove)
        XCTAssertEqual(second.answered.settled, .settled)
    }

    /// A CHANGE WAITS FOR A LAYOUT'S CHILDREN THOUGH NO RUN OF ITS PARAMETERS CARRIES THEM: put elsewhere by another
    /// description, by parameters that land at once, or by a write that lands as the hand lets go.
    func testAChangeWaitsForBodiesWithNoTravelingParameterRun() throws {
        enum Write: CaseIterable {
            case reorder
            case immediate
            case deferred
        }

        for write in Write.allCases {
            let scene = RowScene()
            let panel = Control<Stack>()
            let row = RowLayout(
                items: scene.items.projectedValue,
                gap: scene.gap.projectedValue,
                phase: scene.phase.projectedValue,
                bodies: write == .reorder
                    ? .onChange(response: .milliseconds(900))
                    : .followsLayout(response: .milliseconds(900)))
            let bench = try RowBench(reducesMotion: false) {
                VStack { row }.control(panel)
            }
            let channels = bench.runtime.stateChannels
            let state = try XCTUnwrap(bench.layout.driven[.parameters]?.state)

            if write == .deferred {
                XCTAssertTrue(channels.hold(
                    state,
                    [HeldLane(lane: 0, value: 0, destination: 0)],
                    defers: true))
            }

            let change = try panel.presentationChange {
                if write == .reorder {
                    scene.items.wrappedValue = [2, 1, 0]
                } else {
                    scene.phase.wrappedValue = 1
                }
            }
            bench.frames(4)

            if write == .deferred {
                XCTAssertNil(change.answered.settled)
                XCTAssertTrue(channels.release(
                    state,
                    [ReleasedLane(lane: 0, from: 0,
                                  destination: 0, velocity: 0)],
                    now: bench.clock.time, reducesMotion: false))
                bench.frames(4)
            }

            XCTAssertTrue(bench.runtime.tree.layoutBodiesMove,
                          "\(write): the children still travel")
            XCTAssertNil(change.answered.settled,
                         "\(write): the layout has not rested")

            bench.frames(240)
            XCTAssertFalse(bench.runtime.tree.layoutBodiesMove)
            XCTAssertEqual(change.answered.settled, .settled)
        }
    }

    /// A CHANGE WAITS FOR THE CHILDREN IT MOVED AND NO OTHER: a child following parameters somebody else keeps moving is on its
    /// way for as long as they are.
    func testAChangeWaitsOnlyForTheChildrenItMoved() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(scene, .onChange(response: quick), own: .followsLayout(response: .milliseconds(900)))
        let playing = try XCTUnwrap(scene.phase.projectedValue.motionChannel).move(to: 10, .eased(.seconds(60), curve: .linear))
        bench.frames(4)

        let change = try panel.presentationChange { scene.items.wrappedValue = [0, 2, 1] }
        bench.frames(4)
        XCTAssertNil(change.answered.settled)

        bench.frames(100)
        let children = bench.layout.children
        XCTAssertNotNil(bench.layout.programTravel(of: try XCTUnwrap(children.first)), "the one following is")
        for child in children.dropFirst() { XCTAssertNil(bench.layout.programTravel(of: child)) }
        XCTAssertNil(playing.resultSoFar)
        XCTAssertEqual(change.answered.settled, .settled, "the two it moved have come")
    }

    /// A CHILD A CHANGE MOVED COMES TO REST IN ITS OWN TIME, though parameters somebody else keeps moving carry it on: the
    /// change waits for the way it sent it, never for the place to stand still.
    func testAFollowingChildsWayEndsThoughItsPlaceGoesOn() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(scene, .followsLayout(response: .milliseconds(300)))
        let playing = try XCTUnwrap(scene.phase.projectedValue.motionChannel).move(to: 10, .eased(.seconds(60), curve: .linear))
        bench.frames(4)

        let change = try panel.presentationChange { scene.items.wrappedValue = [2, 1, 0] }
        bench.frames(4)
        XCTAssertNil(change.answered.settled)

        bench.frames(120)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove, "their places go on")
        XCTAssertNil(playing.resultSoFar)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// AN INSERTION ENDS BY WHAT BECAME OF ITS OWN CHILD: taken away before it came, interrupted; another put beside it, at
    /// rest.
    func testAnInsertionEndsByWhatBecameOfItsOwnChild() throws {
        for undone in [true, false] {
            let scene = RowScene()
            scene.items.wrappedValue = [0]
            let (panel, bench) = try watched(scene, .onChange(response: .milliseconds(900)))

            let insertion = try panel.presentationChange { scene.items.wrappedValue = [0, 1] }
            bench.frames(6)
            XCTAssertLessThan(try XCTUnwrap(bench.placements.last).opacity, 1)
            XCTAssertNil(insertion.answered.settled)

            scene.items.wrappedValue = undone ? [0] : [0, 1, 2]
            bench.frames(240)
            XCTAssertEqual(insertion.answered.settled, undone ? .interrupted : .settled, "undone: \(undone)")
        }
    }

    /// A CHANGE THAT TAKES A CHILD AWAY AS IT MOVES THE OTHERS IS INTERRUPTED BY NOBODY: the child it took away is not one it
    /// waits for - as a card is taken off a deck that turns to the next.
    func testAChangeIsNotInterruptedByWhatItTookAwayItself() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(scene, .followsLayout(response: .milliseconds(300)))

        let change = try panel.presentationChange {
            scene.items.wrappedValue = [1, 2]
            scene.phase.wrappedValue = 1
        }
        bench.frames(4)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)
        XCTAssertNil(change.answered.settled)
        bench.frames(120)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A NUMBER SENT ON INTERRUPTS THE CHANGE WHOSE CHILDREN STILL FOLLOW IT THERE, as it would its run.
    func testANumberSentOnInterruptsTheChildrenFollowingIt() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(scene, .followsLayout(response: .milliseconds(900)))

        let first = try panel.presentationChange { scene.phase.wrappedValue = 1 }
        bench.frames(6)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)
        XCTAssertNil(first.answered.settled)

        let second = try panel.presentationChange { scene.phase.wrappedValue = 2 }
        bench.frames(6)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)
        XCTAssertEqual(first.answered.settled, .interrupted, "sent past the first destination")
        XCTAssertNil(second.answered.settled)

        bench.frames(240)
        XCTAssertEqual(second.answered.settled, .settled)
    }

    /// A CHANGE WAITS FOR THE NUMBERS IT WROTE, and for the children following those: another number of the same state goes its
    /// own way beside them, whoever sent it and whenever.
    func testAnotherNumberOfAStateIsNoPartOfAChange() throws {
        for follows in [true, false] {
            let at = State(wrappedValue: Corner())
            let panel = Control<Stack>()
            let bench = try RowBench(reducesMotion: false) {
                VStack {
                    Layout([0, 1], parameters: at.projectedValue) { Text("\($0)") } placements: { context, at in
                        context.subviews.indices.map {
                            Placement(Rect(x: at.x + Double($0) * 100, y: at.y, width: 10, height: 10))
                        }
                    }
                    .layoutBodies(follows ? .followsLayout(response: .milliseconds(300)) : .onChange())
                    .motionLaw(.eased(.milliseconds(160), curve: .linear), for: at.projectedValue)
                }
                .control(panel)
            }
            // Sent by a command in the turn of the change: born beside its run, and no part of it.
            let playing = try XCTUnwrap(at.projectedValue.x.motionChannel).move(to: 1_000, .eased(.seconds(60), curve: .linear))
            let change = try panel.presentationChange { at.wrappedValue.y = 100 }
            bench.frames(6)
            XCTAssertNil(change.answered.settled)

            bench.frames(120)
            XCTAssertNil(playing.resultSoFar)
            XCTAssertEqual(change.answered.settled, .settled, "follows: \(follows)")
        }
    }

    /// CHILDREN SENT OFF BY WHERE A NUMBER'S MOTION SET OUT ARE THE CHANGE'S THAT SENT THE NUMBER, though nothing carries them.
    func testAChangeWaitsForChildrenItsMotionsStartSendsOff() throws {
        let phase = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                Layout([0, 1], parameters: phase.projectedValue) { Text("\($0)") } placements: { _, at, start in
                    (0..<2).map { Placement(Rect(x: (Double($0) - at) * 100, y: start * 50, width: 10, height: 10)) }
                }
                .layoutBodies(.onChange(response: .milliseconds(900)))
                .motionLaw(.none, for: phase.projectedValue)
            }
            .control(panel)
        }

        let change = try panel.presentationChange { phase.wrappedValue = 1 }
        bench.frames(4)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove, "on their way down")
        XCTAssertNil(change.answered.settled, "its own number sent them off")

        bench.frames(240)
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A LAYOUT THAT LEAVES INTERRUPTS THE CHANGE WHOSE CHILDREN WERE ON THEIR WAY IN IT.
    func testALayoutThatLeavesInterruptsTheChangeOfItsChildren() throws {
        let (scene, shown, panel) = (RowScene(), State(wrappedValue: true), Control<Stack>())
        let row = RowLayout(
            items: scene.items.projectedValue, gap: scene.gap.projectedValue, phase: scene.phase.projectedValue,
            bodies: .onChange(response: .milliseconds(900)))
        let bench = try RowBench(reducesMotion: false) {
            VStack { if shown.wrappedValue { row } }.control(panel)
        }

        let change = try panel.presentationChange { scene.items.wrappedValue = [2, 1, 0] }
        bench.frames(6)
        XCTAssertNil(change.answered.settled, "on their way")
        shown.wrappedValue = false
        bench.frames(6)
        XCTAssertEqual(change.answered.settled, .interrupted, "their layout left first")
    }

    /// A LAYOUT WHOSE ROOM GOES KEEPS NO CHANGE WAITING: its children are shown nowhere, and their ways end in their own time.
    func testALayoutWithNoRoomEndsItsChildrensWays() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(scene, .onChange(response: .milliseconds(300)))

        let change = try panel.presentationChange { scene.items.wrappedValue = [2, 1, 0] }
        bench.frames(4)
        XCTAssertNil(change.answered.settled)
        bench.layout.reportFrame([0, 0, 0, 0, 0, 0, 0, 0], in: bench.runtime)
        bench.frames(120)
        XCTAssertEqual(change.answered.settled, .settled)
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove, "and no frame is asked for any more")
    }

    /// A SECOND DESCRIPTION INTERRUPTS THE FIRST AS SOON AS THE FIRST SENT ITS CHILDREN, the window for a layout pass still open.
    func testASecondDescriptionInterruptsInTheFirstsLayoutWindow() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(scene, .onChange(response: .milliseconds(900)))

        let first = try panel.presentationChange { scene.gap.wrappedValue = 50 }
        bench.frames(1)
        XCTAssertEqual(first.answered.applied, true)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)

        let second = try panel.presentationChange { scene.gap.wrappedValue = 80 }
        bench.frames(6)
        XCTAssertEqual(first.answered.settled, .interrupted, "its children were on their way")
        XCTAssertNil(second.answered.settled)

        bench.frames(240)
        XCTAssertEqual(second.answered.settled, .settled)
    }

    /// A WRITE THAT MOVES NOTHING TAKES NO CHILD OF ANOTHER'S: the value a state already has, or a number no child follows.
    func testAWriteThatMovesNoChildTakesNoneOnItsWay() throws {
        for equal in [true, false] {
            let scene = RowScene()
            let (panel, bench) = try watched(scene, .onChange(response: .milliseconds(900)))

            scene.items.wrappedValue = [2, 1, 0]
            bench.frames(6)
            XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)

            let change = try panel.presentationChange { scene.phase.wrappedValue = equal ? 0 : 1 }
            bench.frames(4)
            XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)
            XCTAssertEqual(change.answered.applied, true)
            XCTAssertEqual(change.answered.settled, .settled, "equal: \(equal)")
        }
    }

    /// A NUMBER THAT ARRIVES IS FOLLOWED BY THE CHILDREN IT MOVED ALONE: one another number of the same state still carries is
    /// none of the change's, and what sends its own number on finds it at rest.
    func testAnArrivalTakesOnlyChildrenCarriedByItsNumber() throws {
        let at = State(wrappedValue: Corner())
        let panel = Control<Stack>()
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                Layout([0, 1], parameters: at.projectedValue) { item in
                    Text("\(item)").layoutBody(
                        item == 0
                            ? .followsLayout(response: .milliseconds(900))
                            : LayoutBody.none)
                } placements: { _, at in
                    [
                        Placement(Rect(x: at.x, y: 0, width: 10, height: 10)),
                        Placement(Rect(x: 200, y: at.y, width: 10, height: 10)),
                    ]
                }
                .motionLaw(.none, for: at.projectedValue)
            }
            .control(panel)
        }

        at.wrappedValue.x = 100
        bench.frames(4)
        let first = try XCTUnwrap(bench.layout.children.first)
        XCTAssertNotNil(bench.layout.programTravel(of: first))

        let vertical = try panel.presentationChange {
            at.wrappedValue.y = 80
        }
        bench.frames(4)

        XCTAssertEqual(bench.placements[1].bounds.y, 80)
        XCTAssertNotNil(bench.layout.programTravel(of: first))
        XCTAssertEqual(vertical.answered.settled, .settled,
                       "only the horizontal child is still moving")

        at.wrappedValue.y = 120
        bench.frames(4)
        XCTAssertEqual(vertical.answered.settled, .settled,
                       "the vertical child had already arrived")
    }

    /// CHILDREN OF TWO NUMBERS THAT MOVE IN THE SAME FRAMES ARE TOLD APART, each by the number its place follows.
    func testChildrenOfTwoNumbersMovingAtOnceAreToldApart() throws {
        let at = State(wrappedValue: Corner())
        let panel = Control<Stack>()
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                Layout([0, 1], parameters: at.projectedValue) { item in
                    Text("\(item)").layoutBody(.followsLayout(response: .milliseconds(item == 0 ? 2_000 : 100)))
                } placements: { _, at in
                    [
                        Placement(Rect(x: at.x, y: 0, width: 10, height: 10)),
                        Placement(Rect(x: 0, y: at.y, width: 10, height: 10)),
                    ]
                }
                .motionLaw(.eased(.milliseconds(160), curve: .linear), for: at.projectedValue)
            }
            .control(panel)
        }

        _ = try XCTUnwrap(at.projectedValue.x.motionChannel).move(to: 1_000, .eased(.milliseconds(400), curve: .linear))
        let vertical = try panel.presentationChange { at.wrappedValue.y = 100 }
        bench.frames(12)
        let children = bench.layout.children
        XCTAssertNotNil(bench.layout.programTravel(of: children[1]), "the vertical child comes on behind")
        XCTAssertNil(vertical.answered.settled)

        bench.frames(36)
        XCTAssertNil(bench.layout.programTravel(of: children[1]))
        XCTAssertNotNil(bench.layout.programTravel(of: children[0]), "the horizontal one, much slower, is on its way")
        XCTAssertEqual(vertical.answered.settled, .settled)
    }

    /// A NUMBER SENT ON INTERRUPTS THE CHILDREN IT SENDS ELSEWHERE, and none it leaves where they were going.
    func testANumberSentOnThatMovesNoChildInterruptsNothing() throws {
        let phase = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                Layout([0, 1], parameters: phase.projectedValue) { Text("\($0)") } placements: { _, at in
                    (0..<2).map { Placement(Rect(x: Double($0) * 100 + min(at, 1) * 50, y: 0, width: 10, height: 10)) }
                }
                .layoutBodies(.followsLayout(response: .milliseconds(900)))
                .motionLaw(.none, for: phase.projectedValue)
            }
            .control(panel)
        }

        let change = try panel.presentationChange { phase.wrappedValue = 1 }
        bench.frames(6)
        XCTAssertNil(change.answered.settled)
        phase.wrappedValue = 2
        bench.frames(6)
        XCTAssertNil(change.answered.settled, "the children go where the change sent them")
        bench.frames(240)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A WAY INTERRUPTED IS NOBODY'S: it asks for no frame of its own.
    func testAnInterruptedWayAloneKeepsNoClock() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(
            scene, .followsLayout(response: .milliseconds(900)))

        let change = try panel.presentationChange {
            scene.phase.wrappedValue = 1
        }
        bench.runtime.pump.turn()
        XCTAssertNil(change.answered.settled)

        // A second turn at the same instant, before a spring step.
        scene.phase.wrappedValue = 0
        bench.runtime.pump.turn()
        bench.frames(4)

        XCTAssertEqual(change.answered.settled, .interrupted)
        XCTAssertEqual(bench.shown, [0, 100, 200])
        for child in bench.layout.children {
            XCTAssertNil(bench.layout.programTravel(of: child))
        }
        XCTAssertFalse(bench.runtime.tree.layoutBodiesMove,
                       "no child moves and nobody waits for a way")
        XCTAssertFalse(bench.clock.held)
    }

    /// A CHILD TWO NUMBERS MOVE, EITHER OF THEM ENOUGH, IS THE CHANGE'S THAT SENT BOTH.
    func testAChildEitherOfTwoNumbersMovesIsWaitedFor() throws {
        let at = State(wrappedValue: Corner())
        let panel = Control<Stack>()
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                Layout([0], parameters: at.projectedValue) { Text("\($0)") } placements: { _, at in
                    [Placement(Rect(x: max(at.x, at.y), y: 0, width: 10, height: 10))]
                }
                .layoutBodies(.followsLayout(response: .milliseconds(900)))
                .motionLaw(.none, for: at.projectedValue)
            }
            .control(panel)
        }

        let change = try panel.presentationChange { at.wrappedValue = Corner(x: 100, y: 100) }
        bench.frames(4)
        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove, "on its way")
        XCTAssertNil(change.answered.settled, "the two numbers it sent moved the child")
        bench.frames(240)
        XCTAssertEqual(change.answered.settled, .settled)
    }

    /// A NUMBER SENT ON THAT MOVES NO CHILD BRINGS ITS CHANGE NO CHILD: one still on its way by the number's movement before is that
    /// movement's.
    func testAClampedWriteDoesNotInheritAnEarlierWay() throws {
        let phase = State(wrappedValue: 0.0)
        let panel = Control<Stack>()
        let bench = try RowBench(reducesMotion: false) {
            VStack {
                Layout([0], parameters: phase.projectedValue) {
                    Text("\($0)")
                } placements: { _, at in
                    [Placement(Rect(x: min(at, 1) * 100, y: 0,
                                    width: 10, height: 10))]
                }
                .layoutBodies(.followsLayout(response: .milliseconds(900)))
                .motionLaw(.none, for: phase.projectedValue)
            }
            .control(panel)
        }

        let first = try panel.presentationChange { phase.wrappedValue = 1 }
        bench.frames(5)
        let second = try panel.presentationChange { phase.wrappedValue = 2 }
        bench.frames(5)

        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)
        XCTAssertNil(first.answered.settled)
        XCTAssertEqual(second.answered.settled, .settled,
                       "the second write changed no child's destination")
        bench.frames(240)
        XCTAssertEqual(first.answered.settled, .settled)
    }

    /// WHAT MOVED EACH VIEW IS ASKED ONLY WHILE A CHANGE WAITS TO KNOW: a movement nobody watches asks its layout once a frame, where
    /// its numbers stand.
    func testAnUnwatchedMovementAsksOnlyWhereItsNumbersStand() throws {
        let at = State(wrappedValue: Corner())
        var mixed = 0
        let bench = try RowBench(reducesMotion: false) {
            Layout([0], parameters: at.projectedValue) {
                Text("\($0)")
            } placements: { _, at in
                if at.x != at.y { mixed += 1 }
                return [Placement(Rect(x: at.x, y: at.y,
                                       width: 10, height: 10))]
            }
            .layoutBodies(.followsLayout())
            .motionLaw(.eased(.milliseconds(320), curve: .linear),
                       for: at.projectedValue)
        }

        mixed = 0
        at.wrappedValue = Corner(x: 100, y: 100)
        bench.frames(6)

        XCTAssertTrue(bench.runtime.stateChannels.isActive)
        XCTAssertEqual(bench.runtime.tree.changes.waitingCount, 0)
        XCTAssertEqual(mixed, 0,
                       "unwatched motion evaluated fabricated mixed samples")
    }

    /// A BODY THAT KEEPS MOVING REMEMBERS ONLY THE CHANGES THAT WAIT: one answered can take no way of it.
    func testAMovingBodyForgetsChangesAlreadyAnswered() throws {
        let scene = RowScene()
        let (panel, bench) = try watched(
            scene, .followsLayout(response: .milliseconds(900)))

        var changes: [PresentationChange] = []
        var ids: [Int] = []
        for step in 1...64 {
            changes.append(try panel.presentationChange {
                scene.phase.wrappedValue = Double(step)
            })
            ids.append(try XCTUnwrap(Renderer.shared.changes.last?.settled))
            bench.frames(2)
        }

        XCTAssertTrue(bench.runtime.tree.layoutBodiesMove)
        XCTAssertTrue(changes.dropLast().allSatisfy {
            $0.answered.settled == .interrupted
        })

        var copy = bench.layout.programPresentation
        let stale = ids.dropLast(2).filter {
            !copy.ways(sentBy: $0).isEmpty
        }
        XCTAssertEqual(stale.count, 0,
                       "the moving body kept answered changes")
    }
}

/// Where a board of two numbers stands.
private struct Corner: LayoutParameters {
    var x = 0.0
    var y = 0.0

    static var axes: [WritableKeyPath<Corner, Double>] { [\.x, \.y] }
}
