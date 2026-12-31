// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// Where a scroller stands: the offset the tree writes, and what its toolkit says it moved to.
@MainActor
final class ScrollerOffsetTests: XCTestCase {
    /// A scroller that scrolls neither way stands at its origin; an offset it stands at already, none, or one that
    /// is no number moves nothing; any other moves it.
    func testAnOffsetTheTreeWritesMovesTheScrollerOnlyWhereItAsksSomething() {
        let standing = Point(x: 0, y: 40)
        XCTAssertEqual(ScrollArithmetic.offsetWritten(Point(x: 0, y: 90), standing: standing, orientations: []),
                       Point(x: 0, y: 0))
        XCTAssertNil(ScrollArithmetic.offsetWritten(Point(x: 0, y: 40.3), standing: standing, orientations: .vertical))
        XCTAssertNil(ScrollArithmetic.offsetWritten(nil, standing: standing, orientations: .vertical))
        XCTAssertNil(ScrollArithmetic.offsetWritten(Point(x: 0, y: .nan), standing: standing, orientations: .vertical))
        XCTAssertEqual(ScrollArithmetic.offsetWritten(Point(x: 0, y: 90), standing: standing, orientations: .vertical),
                       Point(x: 0, y: 90))
    }

    /// An offset written before the first layout waits for it, the last one written - but not where nothing scrolls.
    func testAnOffsetWrittenBeforeTheFirstLayoutWaitsForIt() {
        var offset = ScrollerOffset()
        XCTAssertNil(offset.written(Point(x: 0, y: 40), orientations: .vertical), "no layout yet")
        XCTAssertNil(offset.written(Point(x: 0, y: 90), orientations: .vertical))
        XCTAssertEqual(offset.laidOutNow(), Point(x: 0, y: 90), "the last one written waited")
        XCTAssertNil(offset.laidOutNow(), "moved to once")
        XCTAssertEqual(offset.written(Point(x: 0, y: 20), orientations: .vertical), Point(x: 0, y: 20))

        var still = ScrollerOffset()
        XCTAssertEqual(still.written(Point(x: 5, y: 5), orientations: []), Point(x: 0, y: 0),
                       "a scroller that scrolls neither way stands at its origin at once")
    }

    func testAnExplicitOriginSurvivesUntilTheToolkitsFirstPositionIsKnown() {
        let start = Point(x: 220, y: 0)
        var bound = ScrollerOffset()
        XCTAssertNil(bound.written(.zero, orientations: .horizontal))
        XCTAssertEqual(bound.laidOutNow(startingAt: start), .zero)
        XCTAssertTrue(bound.programMoves(to: .zero))
        XCTAssertNil(bound.laidOutNow(startingAt: start))
        XCTAssertEqual(bound.standing, .zero)

        var free = ScrollerOffset()
        XCTAssertNil(free.laidOutNow(startingAt: start))
        XCTAssertEqual(free.standing, start)
    }

    /// An offset is kept between the scroller's origin and what it reaches.
    func testAnOffsetIsKeptWithinReach() {
        XCTAssertEqual(ScrollArithmetic.kept(Point(x: -5, y: 900), reach: Point(x: 100, y: 300)), Point(x: 0, y: 300))
    }

    /// Before its first layout the last offset written waits - one written back to where the scroller stands
    /// included, which then leaves nothing waiting.
    func testAnOffsetWrittenBackBeforeLayoutLeavesNothingWaiting() {
        var offset = ScrollerOffset()

        XCTAssertNil(offset.written(Point(x: 0, y: 500), orientations: .vertical))
        XCTAssertNil(offset.written(Point(x: 0, y: 0), orientations: .vertical))

        XCTAssertNil(offset.laidOutNow(), "the state says 0, so the scroller stays")
    }

    /// What the toolkit says inside the program's write is the program's move, wherever it stopped the scroller.
    func testWhatTheToolkitSaysInsideTheProgramsWriteIsTheProgramsMove() {
        var offset = ScrollerOffset()
        XCTAssertTrue(offset.programMoves(to: Point(x: 0, y: 300)))

        var heard: (from: Point, to: Point)?
        ProgramWrite.perform { heard = offset.toolkitMoved(to: Point(x: 0, y: 280)) }

        XCTAssertNil(heard, "the program's move")
        XCTAssertEqual(offset.standing, Point(x: 0, y: 280), "where the toolkit stood it")
        XCTAssertEqual(offset.toolkitMoved(to: Point(x: 0, y: 300.2))?.to, Point(x: 0, y: 300.2),
                       "a word near the target, off where the toolkit stood it, is the user's")
    }

    /// A toolkit that settles the program's move to its pixels after saying it inside the write - a layout pass
    /// aligning the scroller - says the program's move still: within half a point of where it stood it. The next
    /// word is the user's.
    func testAToolkitSettlingTheProgramsMoveToItsPixelsSaysTheProgramsMove() {
        var offset = ScrollerOffset()
        XCTAssertTrue(offset.programMoves(to: Point(x: 0, y: 35.46)))
        ProgramWrite.perform { _ = offset.toolkitMoved(to: Point(x: 0, y: 35.46)) }

        XCTAssertNil(offset.toolkitMoved(to: Point(x: 0, y: 35.5)), "settled to a pixel: the program's move")
        XCTAssertEqual(offset.standing, Point(x: 0, y: 35.5))
        XCTAssertEqual(offset.toolkitMoved(to: Point(x: 0, y: 35.8))?.from, Point(x: 0, y: 35.5), "the user's")
    }

    /// A toolkit that says the program's move later is heard arriving within half a point of where the program
    /// moved it; a word further off is the user's, from where the program put it.
    func testAMoveSaidLaterArrivesWithinHalfAPoint() {
        var near = ScrollerOffset()
        XCTAssertTrue(near.programMoves(to: Point(x: 0, y: 100)))
        XCTAssertNil(near.toolkitMoved(to: Point(x: 0, y: 100.3)), "landed a fraction off: the program's move")
        XCTAssertEqual(near.standing, Point(x: 0, y: 100.3))

        var far = ScrollerOffset()
        XCTAssertTrue(far.programMoves(to: Point(x: 0, y: 100)))
        let heard = far.toolkitMoved(to: Point(x: 0, y: 100.7))
        XCTAssertEqual(heard?.from, Point(x: 0, y: 100))
        XCTAssertEqual(heard?.to, Point(x: 0, y: 100.7))
    }

    /// The program's move to where the scroller stands within half a point moves nothing, and nothing waits.
    func testAMoveToWhereTheScrollerStandsMovesNothing() {
        var offset = ScrollerOffset()
        XCTAssertFalse(offset.programMoves(to: Point(x: 0, y: 0.4)))
        XCTAssertEqual(offset.standing, Point(x: 0, y: 0))
        XCTAssertEqual(offset.toolkitMoved(to: Point(x: 0, y: 0.3))?.to, Point(x: 0, y: 0.3), "the user's")
    }

    /// A toolkit that keeps the move within what it reaches itself says where it stopped: its word to come says
    /// that, and is the program's; one that did not move says nothing, and nothing waits.
    func testAToolkitStoppingTheMoveSaysWhere() {
        var stopped = ScrollerOffset()
        XCTAssertTrue(stopped.programMoves(to: Point(x: 0, y: 900)))
        stopped.programLanded(at: Point(x: 0, y: 640))
        XCTAssertEqual(stopped.standing, Point(x: 0, y: 640))
        XCTAssertNil(stopped.toolkitMoved(to: Point(x: 0, y: 640)), "the end the toolkit stopped it at")

        var still = ScrollerOffset()
        XCTAssertTrue(still.programMoves(to: Point(x: 0, y: 900)))
        still.programLanded(at: Point(x: 0, y: 0))
        XCTAssertEqual(still.toolkitMoved(to: Point(x: 0, y: 0.2))?.to, Point(x: 0, y: 0.2),
                       "a move that went nowhere leaves nothing waiting")
    }

    /// The user taking hold makes a move of the program's still on its way theirs.
    func testTheUsersHoldMakesAMoveOnItsWayTheirs() {
        var offset = ScrollerOffset()
        XCTAssertTrue(offset.programMoves(to: Point(x: 0, y: 100)))
        offset.userTookHold()

        let heard = offset.toolkitMoved(to: Point(x: 0, y: 100))
        XCTAssertNil(heard, "standing where the program put it is no move")
        XCTAssertEqual(offset.toolkitMoved(to: Point(x: 0, y: 100.2))?.from, Point(x: 0, y: 100))
    }

    /// A program move starts at half a point on either axis, even when both coordinates just below it are ignored.
    func testEitherAxisCanReachTheHalfPointThreshold() {
        let below = 0.5.nextDown
        for boundary in [Point(x: 0.5, y: 0), Point(x: 0, y: 0.5)] {
            var offset = ScrollerOffset()
            XCTAssertFalse(offset.programMoves(to: Point(x: below, y: below)))
            XCTAssertEqual(offset.standing, .zero)
            XCTAssertTrue(offset.programMoves(to: boundary))
            XCTAssertEqual(offset.standing, boundary)
        }
    }

    /// A delayed report half a point off the target is user input, including when the toolkit lands below the target.
    func testDelayedReportAtTheThresholdIsUserInput() {
        var offset = ScrollerOffset()
        let target = Point(x: 10, y: 20)
        let landed = Point(x: 9.5, y: 20)
        XCTAssertTrue(offset.programMoves(to: target))
        let report = offset.toolkitMoved(to: landed)
        XCTAssertEqual(report?.from, target)
        XCTAssertEqual(report?.to, landed)
        XCTAssertEqual(offset.standing, landed)
    }

    /// An offset waiting for the first layout goes once the scroller scrolls neither way: laid out, it stands at its
    /// origin.
    func testAScrollerThatScrollsNeitherWayKeepsNoOffsetWaiting() {
        var offset = ScrollerOffset()
        let requested = Point(x: 0, y: 160)
        XCTAssertNil(offset.written(requested, orientations: .vertical))
        XCTAssertEqual(offset.written(requested, orientations: []), .zero)
        XCTAssertEqual(offset.laidOutNow() ?? offset.standing, .zero)
    }

    /// A change in reach preserves the end independently on each axis, including the half-point edge.
    func testOnlyAnAxisAtItsEndFollowsTheNewReach() {
        let before = Point(x: 20, y: 40)
        let after = Point(x: 50, y: 60)
        let xAtEnd = Point(x: 19.5, y: 39.5.nextDown)
        let yAtEnd = Point(x: 19.5.nextDown, y: 39.5)
        XCTAssertEqual(ScrollArithmetic.keptAtEnd(xAtEnd, reach: before, now: after), Point(x: 50, y: xAtEnd.y))
        XCTAssertEqual(ScrollArithmetic.keptAtEnd(yAtEnd, reach: before, now: after), Point(x: yAtEnd.x, y: 60))
    }

    /// A SCROLLER MOVED STAYS WITHIN ITS REACH, down and across; one a pull holds past its start stays pulled as far.
    func testAScrollerIsMovedWithinItsReach() {
        let reach = Point(x: 40, y: 100)
        func moved(_ y: Double, by delta: Double) -> Double {
            ScrollArithmetic.moved(Point(x: 5, y: y), by: delta, across: false, reach: reach).y
        }
        XCTAssertEqual(moved(20, by: 30), 50)
        XCTAssertEqual(moved(20, by: 300), 100, "no farther than its end")
        XCTAssertEqual(moved(20, by: -60), 0, "nor before its start")
        XCTAssertEqual(moved(130, by: 0), 100, "one past its end comes back")
        XCTAssertEqual(moved(-30, by: -10), -30, "a pull holds it where it is")
        XCTAssertEqual(ScrollArithmetic.moved(Point(x: 5, y: 7), by: 60, across: true, reach: reach), Point(x: 40, y: 7))
        XCTAssertEqual(ScrollArithmetic.moved(Point(x: 0, y: 7), by: 17, across: false, reach: Point(x: 0, y: 0)).y, 0)
    }
}
