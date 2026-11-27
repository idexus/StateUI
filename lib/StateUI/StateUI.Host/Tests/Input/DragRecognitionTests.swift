// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

@MainActor
final class DragRecognitionTests: XCTestCase {
    /// A press is a drag once it moved more than the distance along either axis: it starts, and each move after is
    /// measured from where the press went down.
    func testAPressBecomesADragOnlyPastTheSystemsDistance() {
        var drag = DragRecognition(distance: .eachAxis(x: 4, y: 3))
        drag.pressed(at: Point(x: 100, y: 100))

        XCTAssertEqual(drag.moved(to: Point(x: 104, y: 97)), [], "at the distance, still a press")
        XCTAssertFalse(drag.isDragging)
        let from = Point(x: 100, y: 100)
        XCTAssertEqual(drag.moved(to: Point(x: 102, y: 96)),
                       [.drag(.began, x: 0, y: 0, from: from), .drag(.changed, x: 2, y: -4, from: from)],
                       "past it down, though not across")
        XCTAssertTrue(drag.isDragging)
        XCTAssertEqual(drag.moved(to: Point(x: 101, y: 100)), [.drag(.changed, x: 1, y: 0, from: from)],
                       "back near, still dragging")
        XCTAssertEqual(drag.ended(letGo: true), .drag(.ended, x: 1, y: 0, from: from))
        XCTAssertFalse(drag.isDragging)
    }

    /// A press a host measures in its window - which the view a drag moves does not move - tells its drag where it
    /// went down in the view's own points.
    func testAPressMeasuredInTheWindowStartsWhereItIsInTheView() {
        var drag = DragRecognition(distance: .eachAxis(x: 0, y: 0))
        drag.pressed(at: Point(x: 300, y: 412), inView: Point(x: 50, y: 12))

        XCTAssertEqual(drag.moved(to: Point(x: 240, y: 432)).last,
                       .drag(.changed, x: -60, y: 20, from: Point(x: 50, y: 12)))
        XCTAssertEqual(drag.ended(letGo: true), .drag(.ended, x: -60, y: 20, from: Point(x: 50, y: 12)))
    }

    /// Where the platform measures a radius, the press is a drag once it moved more than it any way.
    func testARadiusIsMeasuredAnyWay() {
        var drag = DragRecognition(distance: .radius(5))
        drag.pressed(at: Point(x: 0, y: 0))

        XCTAssertEqual(drag.moved(to: Point(x: 3, y: 4)), [], "five away is still the press")
        XCTAssertEqual(drag.moved(to: Point(x: 4, y: 4)).first, .drag(.began, x: 0, y: 0, from: Point(x: 0, y: 0)))
    }

    /// A press that never became a drag ends with nothing; one the platform takes away is cancelled; a move with no
    /// press, or after one ended, is nothing; the next press starts anew.
    func testAPressEndsItsDragAndOnlyItsOwn() {
        var drag = DragRecognition(distance: .eachAxis(x: 4, y: 4))
        XCTAssertEqual(drag.moved(to: Point(x: 50, y: 50)), [], "no press")

        drag.pressed(at: Point(x: 0, y: 0))
        _ = drag.moved(to: Point(x: 2, y: 2))
        XCTAssertNil(drag.ended(letGo: true), "a press, never a drag")
        XCTAssertEqual(drag.moved(to: Point(x: 20, y: 0)), [], "after the press let go")

        drag.pressed(at: Point(x: 10, y: 10))
        XCTAssertEqual(drag.moved(to: Point(x: 30, y: 10)).last,
                       .drag(.changed, x: 20, y: 0, from: Point(x: 10, y: 10)),
                       "from the new press")
        XCTAssertEqual(drag.ended(letGo: false), .drag(.cancelled, x: 20, y: 0, from: Point(x: 10, y: 10)),
                       "taken away")
    }

    /// A press held before it passed the distance is the long press's: it drags nothing after, however far it moves, and
    /// stays held after it lets go - its release is no tap - until the next press.
    func testAPressHeldBeforeTheDistanceIsALongPress() {
        var drag = DragRecognition(distance: .radius(4))
        drag.pressed(at: Point(x: 0, y: 0))
        _ = drag.moved(to: Point(x: 2, y: 2))

        XCTAssertTrue(drag.longPressed(), "still within the distance")
        XCTAssertTrue(drag.wasLongPressed)
        XCTAssertEqual(drag.moved(to: Point(x: 40, y: 0)), [], "a press held drags nothing")
        XCTAssertNil(drag.ended(letGo: true))
        XCTAssertTrue(drag.wasLongPressed, "its release is no tap")

        drag.pressed(at: Point(x: 0, y: 0))
        XCTAssertFalse(drag.wasLongPressed, "the next press is no long press yet")
    }

    /// A press that became a drag is no long press; where no press is followed, nothing stops the platform's long press.
    func testAPressDraggedIsNoLongPress() {
        var drag = DragRecognition(distance: .radius(4))
        XCTAssertTrue(drag.longPressed(), "no press followed: the platform's long press stands")
        XCTAssertFalse(drag.wasLongPressed)

        drag.pressed(at: Point(x: 0, y: 0))
        _ = drag.moved(to: Point(x: 10, y: 0))
        XCTAssertFalse(drag.longPressed())
        XCTAssertFalse(drag.wasLongPressed)
        XCTAssertEqual(drag.moved(to: Point(x: 12, y: 0)), [.drag(.changed, x: 12, y: 0, from: Point(x: 0, y: 0))],
                       "the drag goes on")
    }
}
