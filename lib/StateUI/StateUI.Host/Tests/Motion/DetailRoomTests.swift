// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUIHost
import XCTest

/// Where a sidebar view's detail rests: the room as it stands now, less what the sidebar's column took as it last
/// stood so - a window resized while the sidebar was folded moves the detail's rest with it.
final class DetailRoomTests: XCTestCase {
    func testADetailRestsInTheRoomAsItStandsLessTheColumnAsItLastStood() {
        var room = DetailRoom()
        room.stood(932, in: 1200, shown: true)

        XCTAssertEqual(room.width(in: 700, shown: true, column: 0), 432, "the window narrowed while folded")
        XCTAssertEqual(room.width(in: 1500, shown: true, column: 0), 1232, "the window widened while folded")
        XCTAssertEqual(room.width(in: 1200, shown: true, column: 0), 932, "the same room")
    }

    func testShownAndFoldedEachKeepWhatTheColumnTookThere() {
        var room = DetailRoom()
        room.stood(932, in: 1200, shown: true)
        room.stood(1152, in: 1200, shown: false)

        XCTAssertEqual(room.width(in: 1000, shown: true, column: 0), 732)
        XCTAssertEqual(room.width(in: 1000, shown: false, column: 0), 952)
    }

    func testAPlaceNeverStoodInTakesTheHostsReckoningOfTheColumn() {
        var room = DetailRoom()
        room.stood(1152, in: 1200, shown: false)

        XCTAssertEqual(room.width(in: 800, shown: true, column: 269), 531)
        room.stood(500, in: 800, shown: true)
        XCTAssertEqual(room.width(in: 800, shown: true, column: 269), 500, "once stood, what it took there")
    }
}
