// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// The browser's font size changed while the page stands: words a layout's program measured are measured again, and
/// the layout stands at their new size - and at the old once it comes back. The browser holds the font size, so the
/// suite runs it in one (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebTextSizeTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
        WebRuntime.shared?.finish()
    }

    func testWordsAProgramMeasuredStandAtTheBrowsersNewFontSize() throws {
        let host = WebRuntime.running {
            VStack {
                Layout([0]) { _ in
                    Text("Words")
                } placements: { context in
                    [Placement(context.bounds)]
                }
                .measure { context in context.subviews[0].sizeThatFits() }
                .accessibilityIdentifier("measured")
            }
        }
        defer {
            WebBrowser.ask([("fontSize", .number(16))])
            host.finish()
        }
        for _ in 0..<3 { host.step() }
        let standing = try height()
        XCTAssertGreaterThan(standing, 0)
        for size in [32.0, 16] {
            WebBrowser.ask([("fontSize", .number(size))])
            WebBrowser.pause()
            for _ in 0..<6 { host.step() }
            if size == 32 {
                XCTAssertGreaterThan(try height(), standing * 1.5, "grown")
            } else {
                XCTAssertEqual(try height(), standing, "back")
            }
        }
    }

    /// The height of the layout's box, in CSS pixels.
    private func height() throws -> Double {
        try XCTUnwrap(WebBrowser.number(
            "document.querySelector('[data-identifier=\"measured\"]').getBoundingClientRect().height", on: 0))
    }
}
