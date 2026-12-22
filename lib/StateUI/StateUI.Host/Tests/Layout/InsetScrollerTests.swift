// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// A scroller keeping its contributions clear: one geometry, one clearance applied.
@MainActor
final class InsetScrollerTests: XCTestCase {
    private func top(_ value: Double) -> Clearance { Clearance(top: value, left: 0, bottom: 0, right: 0) }

    /// ONE GEOMETRY APPLIES ONE CLEARANCE: the page's and every local inset's together, never a sum on its way.
    func testOneGeometryAppliesOneClearance() {
        let scroller = RecordingScroller()
        scroller.keepClear(page: top(60), local: [1: top(30), 2: top(20)])
        XCTAssertEqual(scroller.applied, [top(110)])

        scroller.keepClear(page: top(60), local: [1: top(30)])
        XCTAssertEqual(scroller.applied.last, top(90), "a band gone takes only its own part")
        XCTAssertEqual(scroller.applied.count, 2)
    }

    /// A CONTRIBUTION GONE FROM ONE GEOMETRY TAKES ITS FOLLOWER WITH IT: nothing hears the scroller for it.
    func testAContributionGoneTakesItsFollower() {
        let scroller = RecordingScroller()
        scroller.keepLocal(top(30), by: 3, follow: {})
        scroller.keepClear(page: top(60), local: [1: top(20)])
        XCTAssertNil(scroller.scrollClearances.followers[3])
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
