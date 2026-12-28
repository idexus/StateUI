// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

final class GridIntervalTests: XCTestCase {
    func testACellCanChangeBeforeItsTracksAndEachSpanHasItsOwnThreshold() {
        var cell = LayoutValues()
        let tracks = Thresholds(1).from(640, 2)
        cell.gridRules[.gridColumn] = Thresholds(0).from(480, 1)
        cell.gridRules[.gridRow] = Thresholds(1).from(480, 0)
        cell.gridRules[.gridRowSpan] = Thresholds(1).from(500, 2)
        cell.gridRules[.gridColumnSpan] = Thresholds(1).from(600, 2)
        func interval(_ width: Double) -> Range<Double> {
            cell.gridInterval(at: width, within: tracks.interval(at: width))
        }
        XCTAssertEqual(interval(479.9), (-Double.infinity)..<480)
        XCTAssertEqual(interval(480), 480..<500)
        XCTAssertEqual(interval(500), 500..<600)
        XCTAssertEqual(interval(600), 600..<640)
        XCTAssertEqual(interval(640), 640..<Double.infinity)
        XCTAssertEqual(cell.inGrid(width: 480).row, 0)
        XCTAssertEqual(cell.inGrid(width: 479.9).row, 1)
    }
}
