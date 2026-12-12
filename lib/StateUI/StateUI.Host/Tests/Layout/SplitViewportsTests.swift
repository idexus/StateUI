// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost


@MainActor
final class SplitViewportsTests: XCTestCase {
    private final class Pane {}



    func testMovingDividersAbovePanesPreservesThePlaceOfAnExitingPane() {
        let places = TravelingPlaces()
        places.isOverlay = { [11, 21].contains($0) }
        let mounts: [UInt64] = [10, 11, 20, 21, 30, 40]
        let order = places.drawingOrder(of: mounts, kept: [20, 21], placedBy: [])
        XCTAssertEqual(order.map { mounts[$0] }, [10, 20, 30, 40, 11, 21])
    }

    func testAPaneInTwoScrolledDocumentsCountsBothOffsetsOnce() {
        let pane = SplitPaneFrame(slot: Rect(x: 200, y: 100, width: 50, height: 30),
                                  contentOffset: Point(x: 12, y: 20), documentOffset: Point(x: 40, y: 3))
        XCTAssertEqual(pane.place(Point(x: 7, y: 9)), Point(x: 155, y: 86))
    }

    func testViewportsSurviveReorderingAndExitOnlyAsLongAsTheirMount() {
        let viewports = SplitViewports<Pane>()
        let first = viewports.pane(for: 10, make: Pane.init)
        weak let leaving = viewports.pane(for: 20, make: Pane.init)
        viewports.keep(mounts: [20, 10], exiting: [])
        XCTAssertTrue(viewports.pane(for: 10, make: Pane.init) === first)
        viewports.keep(mounts: [10], exiting: [20])
        XCTAssertNotNil(leaving)
        viewports.keep(mounts: [10], exiting: [])
        XCTAssertNil(leaving)
        XCTAssertNotNil(viewports[10])
    }
}
