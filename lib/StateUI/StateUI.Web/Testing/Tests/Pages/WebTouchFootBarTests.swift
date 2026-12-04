// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The bar at a page's foot on a touch screen. A touch screen, once emulated, holds for the rest of a tab, so the
/// suite runs this class in a browser tab of its own (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebTouchFootBarTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A TOUCH SCREEN'S FOOT STANDS AS IT DID: a phone's foot keeps its buttons' glass.
    func testATouchScreensFootKeepsItsGlass() throws {
        WebBrowser.ask([("touchScreen", .truth(true))])
        let host = WebFootBarTests.groupsOnBothBars()
        host.settle { (try? WebBrowser.evaluate(WebFootBarTests.grounds, on: 0))?.hasPrefix("foot") == true }
        XCTAssertEqual(try WebBrowser.evaluate(WebFootBarTests.grounds, on: 0), "foot drawn")
    }
}
