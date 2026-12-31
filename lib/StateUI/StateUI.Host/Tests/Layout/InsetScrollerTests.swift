// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A scroller keeping clear what its room and its chains take: one geometry, one clearance applied.
@MainActor
final class InsetScrollerTests: XCTestCase {
    private func top(_ value: Double) -> Clearance { Clearance(top: value, left: 0, bottom: 0, right: 0) }

    /// ONE GEOMETRY APPLIES ONE CLEARANCE: the room's part and the chains' together, never a sum on its way; a part gone
    /// takes only its own.
    func testOneGeometryAppliesOneClearance() {
        let scroller = RecordingScroller()
        scroller.keepClear(room: top(60), chain: top(50))
        XCTAssertEqual(scroller.applied, [top(110)])

        scroller.keepClear(room: top(60), chain: nil)
        XCTAssertEqual(scroller.applied, [top(110), top(60)], "the chains gone")
    }

    /// A ROOM'S PART TURNS UNDER A CHAIN'S AS IT STANDS.
    func testARoomsPartLeavesAChainsStanding() {
        let scroller = RecordingScroller()
        scroller.keepClear(room: top(60), chain: top(50))
        scroller.keepClear(top(20))
        XCTAssertEqual(scroller.applied.last, top(70))
    }
}

/// A scroller recording each clearance it applies.
@MainActor
private final class RecordingScroller: InsetScroller {
    var standing: (offset: Point, reach: Point) = (Point(x: 0, y: 400), Point(x: 0, y: 400))
    var scrollClearances = ScrollClearances()
    var applied: [Clearance] = []

    func applyClearance(_ value: Clearance) { applied.append(value) }
}
