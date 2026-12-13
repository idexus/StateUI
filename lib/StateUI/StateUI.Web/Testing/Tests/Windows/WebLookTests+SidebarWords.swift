// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
@_spi(Host) import StateUIConformance
import XCTest

/// The detail's words beside a sidebar view's sidebar as it hides and shows, laid out by the browser.
extension WebLookTests {
    /// With motion reduced, the sidebar beside the detail hidden and shown again: the detail's words rest as tall as
    /// they are in the room they rest in, cut nowhere.
    func testWithMotionReducedTheDetailsWordsRestAsTallAsTheyAre() throws {
        let shows = State(wrappedValue: true)
        let host = WebRuntime.running(reducesMotion: true) {
            SidebarView {
                Text("Folders").pageTitle("Library")
            } detail: {
                VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)) }
            }
            .showsSidebar(shows.projectedValue)
        }
        let split = "document.querySelector('.stateui-split')"
        let words = "[...document.querySelectorAll('.stateui-detail *')]"
            + ".find((e) => e.childElementCount === 0 && e.textContent.startsWith('Words'))"
        let sidebar = { try? WebBrowser.evaluate("\(split)?.dataset.sidebar", on: 0) }
        host.settle { sidebar() == "shown" }

        for (shown, name) in [(false, "hidden"), (true, "shown"), (false, "hidden again")] {
            shows.wrappedValue = shown
            host.settle { sidebar() == (shown ? "shown" : "hidden") }
            host.settle { (try? WebBrowser.number("\(split).getAnimations().length", on: 0)) == 0 }
            let height = try WebBrowser.number("\(words).getBoundingClientRect().height", on: 0) ?? -1
            let needs = try WebBrowser.number("\(words).scrollHeight", on: 0) ?? -2
            let width = try WebBrowser.number("\(words).getBoundingClientRect().width", on: 0) ?? -1

            XCTAssertGreaterThan(height, 0, "\(name), shown")
            XCTAssertEqual(height, needs, accuracy: 1, "\(name), as tall as its words, \(width) wide")
        }
    }
}
