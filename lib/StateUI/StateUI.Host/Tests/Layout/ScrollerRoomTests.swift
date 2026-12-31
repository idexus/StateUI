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

    /// A SCROLLER AT ITS END SAYS SO THOUGH ITS ROOM LOST NOTHING ALONG ITS WAY: narrower alone, its content may stand in more
    /// rows, and it ends elsewhere. One short of its end, and one with nothing to reach, say nothing of the kind.
    func testARoomNarrowerAloneSaysItsScrollerStoodAtItsEnd() {
        for (offset, reach, ends) in [(600.0, 600.0, true), (599.6, 600, true), (500, 600, false), (0, 0, false)] {
            var narrow = laidOut()
            let stood: ScrollerRoom.Standing = (Point(x: 0, y: offset), Point(x: 0, y: reach))
            XCTAssertEqual(
                narrow.laidOut(in: Size(width: 200, height: 400), from: stood), ScrollerRoom.Turn(end: nil, wasAtEnd: ends))

            var beside = laidOut()
            beside.keepClear(Clearance(top: 0, left: 100, bottom: 0, right: 0), from: stood)
            XCTAssertEqual(beside.laidOut(in: size, from: stood), ScrollerRoom.Turn(end: nil, wasAtEnd: ends), "a rail beside it")
        }
    }

    /// A TOOLKIT THAT MOVES NOTHING AS A ROOM TURNS IS TOLD WHERE THE END IS NOW: a scroller at its end in the room it had
    /// goes to its end in the one it has, one short of it stays, and one its toolkit rounded within a pixel of it counts.
    func testARoomThatTurnedAlreadyKeepsTheEnd() {
        for (stood, slack, end) in [(300.0, 0.0, 400.0), (299.2, 1, 400), (299.2, 0, nil), (120, 1, nil)] as [(Double, Double, Double?)] {
            var room = ScrollerRoom()
            XCTAssertNil(room.turned(to: Size(width: 200, height: 500), standing: (Point(x: 0, y: stood), Point(x: 0, y: 300))))
            // Its room shrank by 100, its content the same: it reaches 100 on and stands where it stood.
            let turn = room.turned(
                to: Size(width: 200, height: 400), standing: (Point(x: 0, y: stood), Point(x: 0, y: 400)), within: slack)
            XCTAssertEqual(turn?.end?.y, end, "stood at \(stood), within \(slack)")
            XCTAssertNil(
                room.turned(to: Size(width: 200, height: 400), standing: (Point(x: 0, y: stood), Point(x: 0, y: 400))),
                "the same room again")
        }
    }

    /// A room its host turned and kept already is told so: its size read again moves nothing, though the scroller stands past
    /// what it reached before - what it keeps clear went with the size, which no size says.
    func testARoomItsHostKeptAlreadyMovesNothingAsItsSizeIsRead() {
        var room = ScrollerRoom()
        let (tall, short) = (Size(width: 300, height: 800), Size(width: 300, height: 600))
        let standing = (offset: Point(x: 0, y: 2426), reach: Point(x: 0, y: 2456))
        _ = room.turned(to: tall, standing: standing, within: 1)
        var told = room
        told.stands(in: short)
        XCTAssertNil(told.turned(to: short, standing: standing, within: 1))
        XCTAssertNotNil(room.turned(to: short, standing: standing, within: 1)?.end, "read as standing at its end")
    }

    /// An axis a scroller scrolls no way - neither moved nor able to - puts it at no end as the room grows along it.
    func testAStationaryAxisCannotPutAListAtItsEnd() throws {
        for growth in [0.25, 0.5, 1.0] {
            var room = laidOut()
            let turn = try XCTUnwrap(room.turned(
                to: Size(width: 300 + growth, height: 400),
                standing: (Point(x: 0, y: 0), Point(x: 0, y: 2_000)),
                within: 1))

            XCTAssertFalse(turn.wasAtEnd,
                           "a wider stationary axis claimed the list's end")
            XCTAssertNil(turn.end)
        }
    }
}
