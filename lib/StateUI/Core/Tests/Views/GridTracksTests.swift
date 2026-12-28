// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import XCTest
@_spi(Host) @testable import StateUI

/// A grid's rows and columns are written as runs, each a length repeated as often as it says, and reach the host one
/// length a row or column.
@MainActor
final class GridTracksTests: XCTestCase {
    func testCellCoordinatesAndSpansKeepTheirThresholds() {
        let rule = Thresholds(1).from(320, 3)
        let node = Rectangle()
            .gridColumn(byWidth: rule).gridRow(byWidth: rule)
            .gridColumnSpan(byWidth: rule).gridRowSpan(byWidth: rule).node
        for key in [ViewContract.gridColumn, ViewContract.gridRow, ViewContract.gridColumnSpan, ViewContract.gridRowSpan] {
            XCTAssertEqual(node.properties[key.token], rule.memberValue)
        }
    }

    func testAWidthTableChangesAsAUnitWhileConstantTracksCanTravel() {
        let renders = Renders()
        func grid(_ width: Double) -> Node {
            Grid {}
                .columns(byWidth: Thresholds([GridTracks.fill]).from(width, [.fill(count: 2)]))
                .rows(.fixed(width))
                .motionLaw(.eased(.milliseconds(300)))
                .node
        }
        renders.render(grid(300))
        let patch = renders.render(grid(400))
        XCTAssertNil(patch.describedMotions[GridContract.columns.token])
        XCTAssertNotNil(patch.describedMotions[GridContract.rows.token])
    }

    func testARunReachesTheHostOneLengthARowOrColumn() {
        let node = Grid {}
            .rows(.fill, .automatic(count: 2), .fill(count: 5), .fixed(80))
            .columns(.proportional(2, count: 2), .fixed(40, count: 3))
            .node

        let rows: [GridLength] = [.fill, .automatic, .automatic] + Array(repeating: .fill, count: 5) + [.fixed(80)]
        let columns: [GridLength] = [.proportional(2), .proportional(2), .fixed(40), .fixed(40), .fixed(40)]
        XCTAssertEqual(node.properties[GridContract.rows.token], rows.memberValue)
        XCTAssertEqual(node.properties[GridContract.columns.token], columns.memberValue)
    }

    func testATrackListKnownOnlyAtRunTimeReachesTheHostAsTheSameRunsWritten() {
        let widths: [Double] = [40, 80, 120]
        let listed = Grid {}.columns(widths.map { .fixed($0) }).node
        let written = Grid {}.columns(.fixed(40), .fixed(80), .fixed(120)).node

        XCTAssertEqual(listed.properties[GridContract.columns.token], written.properties[GridContract.columns.token])
        XCTAssertEqual(
            Grid {}.rows([.fill, .automatic(count: 2)]).node.properties[GridContract.rows.token],
            Grid {}.rows(.fill, .automatic(count: 2)).node.properties[GridContract.rows.token])
    }

    func testAnyCollectionOfRunsIsTaken() {
        let runs: [GridTracks] = [.fill, .automatic(count: 2), .fixed(80)]

        XCTAssertEqual(
            Grid {}.rows(runs[1...]).node.properties[GridContract.rows.token],
            Grid {}.rows(.automatic(count: 2), .fixed(80)).node.properties[GridContract.rows.token])
    }

    /// An empty list is a declaration like any other: the last one says, as `.rows()` says.
    func testAnEmptyListSaysWhatNoRunsSay() {
        let none = Grid {}.rows().node.properties[GridContract.rows.token]

        XCTAssertEqual(Grid {}.rows([]).node.properties[GridContract.rows.token], none)
        XCTAssertEqual(Grid {}.rows(.fill).rows([GridTracks]()).node.properties[GridContract.rows.token], none)
    }

    func testAStyleTakesAListToo() {
        let style = Style(StyleKey<Grid>("Columns")).columns([.fill(count: 3)])

        XCTAssertEqual(
            style.node.properties[GridContract.columns.token],
            ([GridLength](repeating: .fill, count: 3)).memberValue)
    }

    func testACountBelowOneWritesNone() {
        let node = Grid {}.rows(.fill(count: 0), .automatic, .fixed(10, count: -2)).node

        XCTAssertEqual(node.properties[GridContract.rows.token], ([.automatic] as [GridLength]).memberValue)
    }
}
