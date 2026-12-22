// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import StateUIConformance
import XCTest

/// An inset chain on the Web's layout views: the run that stands its views leaves what the author wrote as it was.
@MainActor
final class WebInsetChainTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A GRID AS AN INSET'S CONTENT KEEPS EVERY CHILD SHOWN: the run standing it carries no shade, and darkens no
    /// child as a card's.
    func testAGridAsAnInsetsContentKeepsEveryChildShown() throws {
        let host = WebRuntime.running {
            Grid {
                Text("First").gridRow(0).id("first")
                Text("Second").gridRow(1).id("second")
            }
            .rows(.automatic, .automatic)
            .safeAreaInset(edge: .top, spacing: 0) { Text("Heading").height(30) }
            .width(300).height(180)
        }
        let view = { (id: String) in (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view }
        host.settle { view("second") != nil }
        XCTAssertEqual(try XCTUnwrap(view("second")).opacity, 1, "the second child stands as written")
    }
}
