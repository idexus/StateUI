// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A scroller at its end as the room its content scrolls in turns.
final class ScrollerRoomTests: XCTestCase {
    private let size = Size(width: 300, height: 400)
    private let atEnd: ScrollerRoom.Standing = (Point(x: 0, y: 600), Point(x: 0, y: 600))

    private func laidOut() -> ScrollerRoom {
        var room = ScrollerRoom()
        XCTAssertNil(room.laidOut(in: size, from: (Point(x: 0, y: 0), Point(x: 0, y: 0))), "its first layout turns nothing")
        return room
    }

    private func foot(_ depth: Double) -> Clearance { Clearance(top: 0, left: 0, bottom: depth, right: 0) }

    /// A SCROLLER AT ITS END STAYS THERE AS ITS ROOM SHRINKS OR WHAT IT KEEPS CLEAR GROWS, the two counted together: its
    /// reach grown by what its room lost.
    func testAScrollerAtItsEndStaysThere() {
        var shorter = laidOut()
        XCTAssertEqual(shorter.laidOut(in: Size(width: 300, height: 340), from: atEnd)?.end, Point(x: 0, y: 660))

        var clear = laidOut()
        clear.keepClear(foot(60), from: atEnd)
        XCTAssertEqual(clear.laidOut(in: size, from: atEnd)?.end, Point(x: 0, y: 660), "an inset grown over its foot")

        var both = laidOut()
        both.keepClear(foot(60), from: atEnd)
        let turn = both.laidOut(in: Size(width: 300, height: 460), from: atEnd)
        XCTAssertNil(turn, "a room grown by what it keeps clear leaves its content's as it was")
    }

    /// WHERE IT STOOD IS READ BEFORE ITS TOOLKIT HEARS OF THE CLEARANCE: a reach grown at once counts for no more, and
    /// two clearances before one layout are one turn from the first.
    func testWhereItStoodIsReadBeforeTheClearance() {
        var room = laidOut()
        room.keepClear(foot(20), from: atEnd)
        room.keepClear(foot(60), from: (Point(x: 0, y: 600), Point(x: 0, y: 620)))
        XCTAssertEqual(room.laidOut(in: size, from: (Point(x: 0, y: 600), Point(x: 0, y: 660)))?.end, Point(x: 0, y: 660))
        XCTAssertNil(room.laidOut(in: size, from: atEnd), "laid out again as it stood")
    }

    /// A SCROLLER SHORT OF ITS END STAYS WHERE IT IS, its room's turn told all the same.
    func testAScrollerShortOfItsEndStays() {
        var room = laidOut()
        room.keepClear(foot(60), from: (Point(x: 0, y: 100), Point(x: 0, y: 600)))
        XCTAssertEqual(
            room.laidOut(in: size, from: (Point(x: 0, y: 100), Point(x: 0, y: 660))), ScrollerRoom.Turn(end: nil))
    }
}
