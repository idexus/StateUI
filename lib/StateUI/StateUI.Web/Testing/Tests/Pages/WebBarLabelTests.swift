// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// Words nobody chooses on a page's bar, with their picture. A host runs in the page, so the suite runs it in a
/// browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebBarLabelTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// Each label the bar shows: the color its picture is drawn in, then its words' color.
    static let colors = """
        [...document.querySelectorAll('.stateui-bar-label')]
          .filter((e) => e.getBoundingClientRect().width > 0)
          .map((e) => getComputedStyle(e.firstElementChild).backgroundColor + ' / ' + getComputedStyle(e).color)
          .join(' | ')
        """

    /// A BAR'S LABEL DRAWS ITS ICON IN ITS WORDS' COLOR: two labels, each written in a color of its own, draw their
    /// glyphs each in its own words' color - not the bar's, not the other's.
    func testABarsLabelDrawsItsIconInItsWordsColor() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Mail")
                    .toolbar {
                        Label("Inbox", icon: .platform(.home)).textColor(Color(hex: 0xFF0000))
                        Label("Sent", icon: .platform(.share)).textColor(Color(hex: 0x0000FF))
                    }
            } destination: { _ in Text("Pushed") }
        }
        host.settle { (try? WebBrowser.evaluate(Self.colors, on: 0))?.components(separatedBy: " | ").count == 2 }
        XCTAssertEqual(
            try WebBrowser.evaluate(Self.colors, on: 0),
            "rgb(255, 0, 0) / rgb(255, 0, 0) | rgb(0, 0, 255) / rgb(0, 0, 255)")
    }
}
