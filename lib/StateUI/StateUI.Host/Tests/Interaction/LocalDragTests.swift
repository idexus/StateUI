// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// A view's own drag: when the hand takes it, how it stays under the hand - along its axes, over the others, pinned
// in its layout's room whatever its place does - and how it goes back let go.

import XCTest

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost

@MainActor
final class LocalDragTests: XCTestCase {
    private let bench = LayoutBench()

    /// The hand at `phase` as a toolkit tells `element` - how far it moved since its last report, a press going
    /// down at `point`, lifting at `velocity` - and a frame after it; whether the element took it.
    @discardableResult
    private func hand(
        _ phase: GesturePhase, moved: Point = .zero, velocity: Point? = nil, point: Point? = nil,
        onTrackpad: Bool = false, on element: MountedElement
    ) -> Bool {
        var took = false
        bench.cycle(on: element) { runtime, element in
            took = element.hear(
                .hand(phase, moved: moved, velocity: velocity, point: point, onTrackpad: onTrackpad), in: runtime)
        }
        return took
    }

    /// A wheel's step moving what is under the pointer by `moved`, the pointer at `point` of `element`, the platform
    /// saying it happened `at` that time where it says so, and a frame after it; whether the element took it.
    @discardableResult
    private func wheel(_ moved: Point, point: Point, at time: Double? = nil, on element: MountedElement) -> Bool {
        var took = false
        bench.cycle(on: element) { runtime, element in
            took = element.hear(.wheel(moved, point: point, at: time), in: runtime)
        }
        return took
    }

    /// A rectangle 100 by 40 the hand takes as `drag` says, in a stack.
    private func dragged(_ drag: Interaction) -> () -> Node {
        { VStack { Rectangle().width(100).height(40).interaction(drag) }.node }
    }

    // MARK: - A view no layout program places

    /// A VIEW TAKEN AT ONCE STAYS UNDER THE HAND ALONG ITS AXES, and is where its layout puts it again let go: a
    /// drag across moves it across, however far the hand strays down.
    func testAViewTakenAtOnceStaysUnderTheHandAlongItsAxes() throws {
        bench.mounted(dragged(.drag(.horizontal)))
        let view = try XCTUnwrap(bench.element(.rectangle))
        XCTAssertTrue(view.hearing.contains(.hand))

        hand(.began, point: Point(x: 10, y: 10), on: view)
        XCTAssertTrue(hand(.changed, moved: Point(x: 30, y: 12), on: view))
        XCTAssertEqual(view.drawingTransform.translationX, 30)
        XCTAssertEqual(view.drawingTransform.translationY, 0, "its drag goes across alone")

        hand(.changed, moved: Point(x: -10, y: 0), on: view)
        XCTAssertEqual(view.drawingTransform.translationX, 20)

        hand(.ended, velocity: .zero, on: view)
        XCTAssertEqual(view.drawingTransform.translationX, 0)
    }

    /// A DIRECTIONAL DRAG LEAVES A FIRST MOVE ACROSS ITS AXIS TO WHAT STANDS BEHIND THE VIEW, and takes one along it.
    func testADirectionalDragLeavesAFirstMoveAcrossToWhatStandsBehind() throws {
        bench.mounted(dragged(.drag(.vertical, begins: .directional)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        hand(.began, point: Point(x: 10, y: 10), on: view)
        XCTAssertFalse(hand(.changed, moved: Point(x: 30, y: 4), on: view), "across: not the view's")
        XCTAssertEqual(view.drawingTransform.translationY, 0)
        hand(.ended, velocity: .zero, on: view)

        hand(.began, point: Point(x: 10, y: 10), on: view)
        XCTAssertTrue(hand(.changed, moved: Point(x: 4, y: 30), on: view), "along its axis")
        XCTAssertEqual(view.drawingTransform.translationY, 30)
        XCTAssertEqual(view.drawingTransform.translationX, 0)
    }

    /// THE WAYS A HAND TAKES FROM THE PAGE are its own drag's where that drag begins by its first move: a page that
    /// pans them would take the touch before the view's drag begins; a long press's are none, as the page pans the
    /// touch until the press has stood its time.
    func testTheWaysAHandTakesFromThePageAreItsOwnDrags() throws {
        let drags: [(Interaction, HandWay?)] = [
            (.drag(.vertical, begins: .directional), .vertical),
            (.drag(.horizontal), .horizontal),
            (.drag(.all), .everyWay),
            (.drag(.all, begins: .longPress), nil),
        ]
        for (drag, way) in drags {
            bench.mounted(dragged(drag))
            let view = try XCTUnwrap(bench.element(.rectangle))
            XCTAssertNil(view.handWay, "no numbers of its own")
            XCTAssertEqual(view.handTakesWay, way)
        }
    }

    /// A LONG PRESS TAKES THE VIEW ONCE IT HAS STOOD STILL ITS TIME, then any way; a move before it is not the view's.
    func testALongPressTakesTheViewOnceItStoodStill() throws {
        bench.mounted(dragged(.drag(.all, begins: .longPress)))
        let view = try XCTUnwrap(bench.element(.rectangle))

        hand(.began, point: Point(x: 10, y: 10), on: view)
        XCTAssertFalse(hand(.changed, moved: Point(x: 30, y: 0), on: view), "moved before it stood its time")
        hand(.ended, velocity: .zero, on: view)
        XCTAssertEqual(view.drawingTransform.translationX, 0)

        hand(.began, point: Point(x: 10, y: 10), on: view)
        bench.frames(Int(HandReading.longPress / 16) + 2)
        XCTAssertTrue(hand(.changed, moved: Point(x: 30, y: 20), on: view))
        XCTAssertEqual(view.drawingTransform.translationX, 30)
        XCTAssertEqual(view.drawingTransform.translationY, 20)
    }

    /// A TRACKPAD'S FINGERS TAKE A VIEW AS A PRESS DOES, from where the pointer stands, by their first move along its
    /// drag - and hold no long press however long they rest: fingers resting on a trackpad are no press.
    func testATrackpadsFingersTakeAViewByTheirFirstMoveAndHoldNoLongPress() throws {
        bench.mounted(dragged(.drag(.vertical, begins: .directional)))
        let card = try XCTUnwrap(bench.element(.rectangle))
        hand(.began, point: Point(x: 10, y: 10), onTrackpad: true, on: card)
        XCTAssertTrue(hand(.changed, moved: Point(x: 2, y: -30), on: card), "up: the card's")
        XCTAssertEqual(card.drawingTransform.translationY, -30)
        hand(.ended, velocity: .zero, on: card)

        bench.mounted(dragged(.drag(.all, begins: .longPress)))
        let icon = try XCTUnwrap(bench.element(.rectangle))
        hand(.began, point: Point(x: 10, y: 10), onTrackpad: true, on: icon)
        bench.frames(Int(HandReading.longPress / 16) + 2)
        XCTAssertFalse(hand(.changed, moved: Point(x: 30, y: 20), on: icon), "resting fingers held nothing")
        XCTAssertEqual(icon.drawingTransform.translationX, 0)
    }

    /// A TRACKPAD THE PAGE TELLS AS A WHEEL HOLDS A VIEW AS FINGERS DO: its steps along the view's drag carry it from
    /// where the pointer stands, a first step across it is left to what stands behind, and standing still the wheel
    /// lets the view go - back at its place, and the next wheel finds it free.
    func testAWheelOverAViewTakenByItselfCarriesItUntilItStandsStill() throws {
        bench.mounted(dragged(.drag(.vertical, begins: .directional)))
        let card = try XCTUnwrap(bench.element(.rectangle))
        let at = Point(x: 50, y: 20)
        XCTAssertFalse(wheel(Point(x: 20, y: 2), point: at, on: card), "across: not the card's")
        XCTAssertFalse(card.holdsView)

        for _ in 0..<4 { XCTAssertTrue(wheel(Point(x: 1, y: -12), point: at, on: card)) }
        XCTAssertTrue(card.holdsView, "held by the wheel")
        XCTAssertEqual(card.drawingTransform.translationY, -48, "up with it")
        XCTAssertEqual(card.drawingTransform.translationX, 0, "along its drag alone")

        bench.frames(Int(HandReading.pause / 16) + 40)
        XCTAssertFalse(card.holdsView, "standing still, let go")
        XCTAssertEqual(card.drawingTransform.translationY, 0, accuracy: 0.01, "back at its place")
        XCTAssertFalse(wheel(Point(x: 20, y: 0), point: at, on: card), "free again: across is not the card's")
    }

    /// THE MOMENTUM AFTER A WHEEL LET A CARD GO TAKES NO OTHER CARD: a trackpad's throw goes on as a wheel after the
    /// fingers lift; the first card, let go as the wheel fades, leaves the next one under the pointer, which the
    /// momentum would else take and throw too - every card of a deck closing one after another.
    func testTheMomentumAfterAWheelLetACardGoTakesNoOtherCard() throws {
        bench.mounted {
            VStack {
                Rectangle().width(100).height(40).interaction(.drag(.vertical, begins: .directional))
                Rectangle().width(100).height(40).interaction(.drag(.vertical, begins: .directional))
            }
            .node
        }
        let cards = try XCTUnwrap(bench.element(.rectangle)?.parent).children
        XCTAssertEqual(cards.count, 2)
        let at = Point(x: 50, y: 20)
        for size in [40.0, 40, 40, 40, 36, 32, 28] { wheel(Point(x: 0, y: -size), point: at, on: cards[0]) }
        XCTAssertFalse(cards[0].holdsView, "let go as its wheel faded")

        for size in [24.0, 20, 16, 12, 8] {
            XCTAssertTrue(wheel(Point(x: 0, y: -size), point: at, on: cards[1]), "the momentum, swallowed")
        }
        XCTAssertFalse(cards[1].holdsView, "the next card stays where it is")
        XCTAssertEqual(cards[1].drawingTransform.translationY, 0)

        bench.frames(10)
        XCTAssertTrue(wheel(Point(x: 0, y: -20), point: at, on: cards[1]), "a wheel of its own, after a gap")
        XCTAssertTrue(cards[1].holdsView, "takes the next card")
    }

    /// THE MOMENTUM AFTER A WHEEL LET A CARD GO IS SWALLOWED TO ITS END, by the steps' own times: a browser's momentum
    /// quickens and slows by chance, which is no hand pushing again, and the card's leaving keeps the page busy past a
    /// gap of the frames' clock while the steps behind it came sixteen milliseconds apart - only a gap between the
    /// steps themselves ends it.
    func testTheMomentumAfterAWheelLetACardGoIsSwallowedToItsEnd() throws {
        bench.mounted {
            VStack {
                Rectangle().width(100).height(40).interaction(.drag(.vertical, begins: .directional))
                Rectangle().width(100).height(40).interaction(.drag(.vertical, begins: .directional))
            }
            .node
        }
        let cards = try XCTUnwrap(bench.element(.rectangle)?.parent).children
        let at = Point(x: 50, y: 20)
        var told = 0.0
        func step(_ size: Double, on card: MountedElement, after elapsed: Double = 16) -> Bool {
            told += elapsed
            return wheel(Point(x: 0, y: -size), point: at, at: told, on: card)
        }
        for size in [40.0, 40, 40, 40, 36, 32, 28] { _ = step(size, on: cards[0]) }
        XCTAssertFalse(cards[0].holdsView, "let go as its wheel faded")

        bench.frames(12)
        for size in [24.0, 30, 44, 60, 20, 12] {
            XCTAssertTrue(step(size, on: cards[1]), "the momentum, quickening by chance, swallowed")
        }
        XCTAssertFalse(cards[1].holdsView, "the next card stays where it is")
        XCTAssertEqual(cards[1].drawingTransform.translationY, 0)

        XCTAssertTrue(step(20, on: cards[1], after: 300), "a wheel of its own, after a gap between the steps")
        XCTAssertTrue(cards[1].holdsView, "takes the next card")
    }

    /// LET GO, A VIEW THAT IS A BODY COMES BACK FROM UNDER THE HAND AS ONE, where no layout program places it: it
    /// sets out where the hand left it, and is at its place after its spring; a view of no body is there at once.
    func testLetGoAViewThatIsABodyComesBackAsOne() throws {
        bench.mounted {
            VStack {
                Rectangle()
                    .width(100).height(40)
                    .interaction(.drag(.all))
                    .layoutBody(.onChange(response: .milliseconds(300), damping: 1))
            }
            .node
        }
        let view = try XCTUnwrap(bench.element(.rectangle))

        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 40, y: 20), on: view)
        hand(.ended, velocity: .zero, on: view)
        XCTAssertEqual(view.drawingTransform.translationX, 40, accuracy: 0.000_1, "the frame it is let go: where it was")

        bench.frames(4)
        XCTAssertLessThan(view.drawingTransform.translationX, 40)
        XCTAssertGreaterThan(view.drawingTransform.translationX, 0, "on its way back")
        bench.frames(120)
        XCTAssertEqual(view.drawingTransform.translationX, 0, accuracy: 0.01)
        XCTAssertEqual(view.drawingTransform.translationY, 0, accuracy: 0.01)
    }

    // MARK: - A view a layout program places

    /// A row of three views 100 by 40, 120 apart, moved left by the turn, each taken up and down by the hand,
    /// coming onto its place as `bodies` says.
    private func row(_ turn: State<Double>, bodies: LayoutBody) -> () -> Node {
        {
            Layout([0, 1, 2], parameters: turn.projectedValue) { _ in
                Rectangle().interaction(.drag(.vertical))
            } placements: { _, turn in
                (0..<3).map { Placement(Rect(x: Double($0) * 120 - turn * 50, y: 40, width: 100, height: 40)) }
            }
            .layoutBodies(bodies)
            .node
        }
    }

    /// THE HAND IS MEASURED IN A SPACE IT DOES NOT MOVE: a view the hand takes comes after it, so its own room is no
    /// measure of the hand - a view in a stack is measured in the stack, a layout's view in the layout, which
    /// stands still whatever its program does with the holder the view stands in.
    func testTheHandIsMeasuredInASpaceItDoesNotMove() throws {
        bench.mounted(dragged(.drag(.all)))
        let view = try XCTUnwrap(bench.element(.rectangle))
        XCTAssertTrue(view.handSpace === view.parent, "the stack it stands in")

        let row = LayoutBench()
        row.laid(self.row(State(wrappedValue: 0.0), bodies: .none))
        let layout = try XCTUnwrap(row.layout)
        let placed = try XCTUnwrap(layout.children[1].children.first)
        XCTAssertTrue(placed.handSpace === layout, "the layout, not the holder its program moves")
        XCTAssertFalse(placed.parent === layout)
    }

    /// A LAYOUT'S VIEW STAYS UNDER THE HAND WHILE ITS PLACE MOVES, OVER THE OTHERS: taken as it was shown, pinned to
    /// the hand in the layout's room - the program moving the row moves the others and leaves it - and ranked
    /// above them.
    func testALayoutsViewStaysUnderTheHandWhileItsPlaceMoves() throws {
        let turn = State(wrappedValue: 0.0)
        bench.laid(row(turn, bodies: .none))
        let layout = try XCTUnwrap(bench.layout)
        let view = try XCTUnwrap(layout.children[1].children.first)

        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 7, y: 30), on: view)
        XCTAssertEqual(layout.programPlaces[1].bounds, Rect(x: 120, y: 70, width: 100, height: 40), "down with the hand")
        XCTAssertGreaterThan(layout.programPlaces[1].zIndex, layout.programPlaces[0].zIndex)
        XCTAssertGreaterThan(layout.programPlaces[1].zIndex, layout.programPlaces[2].zIndex)

        turn.wrappedValue = 1
        bench.frames(40)

        XCTAssertEqual(layout.programPlaces[0].bounds.x, -50, "the row moved under it")
        XCTAssertEqual(layout.programPlaces[2].bounds.x, 190)
        XCTAssertEqual(layout.programPlaces[1].bounds, Rect(x: 120, y: 70, width: 100, height: 40), "the held one stays")
    }

    /// THE LAYOUT IS TOLD THE HAND AS THE VIEW'S DRAG TAKES IT: a view taken up and down is told where it stands
    /// and how fast it goes that way alone, however the hand strays across - so a dismissal and a flight the
    /// layout makes of it go the way the view went.
    func testTheLayoutIsToldTheHandAlongTheDragsAxesAlone() throws {
        final class Told { var drags: [ItemDragUpdate<Int>] = [] }
        let (turn, told) = (State(wrappedValue: 0.0), Told())
        bench.laid {
            Layout([0, 1, 2], parameters: turn.projectedValue) { _ in
                Rectangle().interaction(.drag(.vertical))
            } placements: { _, _ in
                (0..<3).map { Placement(Rect(x: Double($0) * 120, y: 40, width: 100, height: 40)) }
            }
            .onItemDragUpdated { told.drags.append($0) }
            .node
        }
        let view = try XCTUnwrap(bench.layout?.children[1].children.first)

        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 25, y: 30), on: view)
        hand(.ended, velocity: Point(x: 300, y: -400), on: view)

        XCTAssertEqual(told.drags.map(\.id), [1, 1, 1])
        XCTAssertEqual(told.drags.map(\.at), [
            Point(x: 130, y: 50), Point(x: 130, y: 80), Point(x: 130, y: 80),
        ], "where the hand took it, then down with it and no way across")
        XCTAssertEqual(told.drags.last?.velocity, Point(x: 0, y: -400), "its speed that way alone")
    }

    /// LET GO, A VIEW OF NO BODY IS AT ITS PLACE AT ONCE, in the others' order again.
    func testLetGoAViewOfNoBodyIsAtItsPlaceAtOnce() throws {
        let turn = State(wrappedValue: 0.0)
        bench.laid(row(turn, bodies: .none))
        let layout = try XCTUnwrap(bench.layout)
        let view = try XCTUnwrap(layout.children[1].children.first)

        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 0, y: 30), on: view)
        hand(.ended, velocity: Point(x: 0, y: 400), on: view)

        XCTAssertEqual(layout.programPlaces[1].bounds, Rect(x: 120, y: 40, width: 100, height: 40))
        XCTAssertEqual(layout.programPlaces[1].zIndex, layout.programPlaces[0].zIndex)
    }

    /// LET GO, A BODY SETS OUT FROM UNDER THE HAND AT THE HAND'S SPEED AND COMES BACK: going on the way the hand
    /// went before its spring turns it, then onto its place.
    func testLetGoABodySetsOutAtTheHandsVelocityAndComesBack() throws {
        let turn = State(wrappedValue: 0.0)
        bench.laid(row(turn, bodies: .onChange(response: .milliseconds(400), damping: 1)))
        let layout = try XCTUnwrap(bench.layout)
        let view = try XCTUnwrap(layout.children[1].children.first)

        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 0, y: 30), on: view)
        hand(.ended, velocity: Point(x: 0, y: 600), on: view)
        XCTAssertEqual(layout.programPlaces[1].bounds.y, 70, "the frame it is let go: where the hand left it")
        XCTAssertTrue(layout.programBodiesMove)

        bench.frames(2)
        XCTAssertGreaterThan(layout.programPlaces[1].bounds.y, 70, "going on at the hand's speed")

        bench.frames(120)
        XCTAssertEqual(layout.programPlaces[1].bounds.y, 40, accuracy: 0.05)
        XCTAssertFalse(layout.programBodiesMove)
    }

    /// A HAND TAKEN AWAY PUTS THE VIEW BACK WITH NO SPEED.
    func testAHandTakenAwayPutsTheViewBack() throws {
        let turn = State(wrappedValue: 0.0)
        bench.laid(row(turn, bodies: .onChange(response: .milliseconds(400), damping: 1)))
        let layout = try XCTUnwrap(bench.layout)
        let view = try XCTUnwrap(layout.children[1].children.first)

        hand(.began, point: Point(x: 10, y: 10), on: view)
        hand(.changed, moved: Point(x: 0, y: 30), on: view)
        hand(.cancelled, on: view)
        bench.frames(2)

        XCTAssertLessThan(layout.programPlaces[1].bounds.y, 70, "coming back at once, carried on by no speed")
    }
}
