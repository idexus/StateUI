// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
import XCTest

/// When a page's bar shows its edge, at its top and at its foot, the same on every host drawing it.
final class ToolbarEdgeTests: XCTestCase {
    /// Something stands under the bar once the rows let under it scroll past their start, and always where content
    /// with no scroller runs under it; nothing where the content stands clear of the top, or its scroller stands at
    /// its start, its first row clear below the bar.
    func testSomethingStandsUnderTheBarOnceTheRowsScrollPastTheirStart() {
        XCTAssertTrue(ToolbarEdge.top.covers(contentRunsUnder: true, scroller: (Point(x: 0, y: 120), .zero)))
        XCTAssertFalse(ToolbarEdge.top.covers(contentRunsUnder: true, scroller: (Point(x: 0, y: 0.4), .zero)),
            "at its start")
        XCTAssertTrue(ToolbarEdge.top.covers(contentRunsUnder: true, scroller: nil), "content with no scroller")
        XCTAssertFalse(ToolbarEdge.top.covers(contentRunsUnder: false, scroller: (Point(x: 0, y: 120), .zero)),
            "content clear of it")
    }

    /// Rows go on past a top bar standing beside the page once its scroller leaves its start; a page with no scroller
    /// has none to go on.
    func testRowsGoOnPastABarBesideThePageOnceTheyLeaveTheirStart() {
        XCTAssertTrue(ToolbarEdge.top.continues(scroller: (Point(x: 0, y: 120), .zero)))
        XCTAssertFalse(ToolbarEdge.top.continues(scroller: (.zero, .zero)), "at its start")
        XCTAssertFalse(ToolbarEdge.top.continues(scroller: nil), "no scroller")
    }

    /// Something stands under the bar while the page's rows run under it short of their end, or while content with
    /// no scroller runs under it; nothing where the content stands clear of the foot, or its scroller stands at its
    /// end, its last row clear above the bar.
    func testSomethingStandsUnderTheBarWhileTheRowsRunShortOfTheirEnd() {
        let end = Point(x: 0, y: 500)
        XCTAssertTrue(ToolbarEdge.bottom.covers(contentRunsUnder: true, scroller: (Point(x: 0, y: 120), end)))
        XCTAssertFalse(
            ToolbarEdge.bottom.covers(contentRunsUnder: true, scroller: (Point(x: 0, y: 499.6), end)), "at its end")
        XCTAssertFalse(ToolbarEdge.bottom.covers(contentRunsUnder: true, scroller: (.zero, .zero)), "rows that fit")
        XCTAssertTrue(ToolbarEdge.bottom.covers(contentRunsUnder: true, scroller: nil), "content with no scroller")
        XCTAssertFalse(
            ToolbarEdge.bottom.covers(contentRunsUnder: false, scroller: (.zero, end)), "content clear of it")
    }

    /// Rows go on past a bar standing beside the page while its scroller stands short of its end; a page with no
    /// scroller has none to go on.
    func testRowsGoOnPastABarBesideThePageShortOfTheirEnd() {
        let end = Point(x: 0, y: 500)
        XCTAssertTrue(ToolbarEdge.bottom.continues(scroller: (Point(x: 0, y: 120), end)))
        XCTAssertFalse(ToolbarEdge.bottom.continues(scroller: (end, end)), "at its end")
        XCTAssertFalse(ToolbarEdge.bottom.continues(scroller: nil), "no scroller")
    }
}
