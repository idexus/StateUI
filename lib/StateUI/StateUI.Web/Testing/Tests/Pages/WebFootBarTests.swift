// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The bar at a page's foot on a desktop. A host runs in the page, so the suite runs it in a browser (the stateui tool's
/// `WebSuite.inBrowser`).
@MainActor
final class WebFootBarTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// What the foot's buttons and groups draw at rest: their fills, their edges' shadows and their outlines; nothing until
    /// they stand.
    static let grounds = """
        (() => {
          const drawn = (bar) => [...document.querySelectorAll(bar + ' :is(button, .stateui-bar-group)')]
            .filter((e) => e.getBoundingClientRect().width > 0 && !e.closest('[hidden]'))
            .map((e) => { const s = getComputedStyle(e); return s.backgroundColor + '/' + s.boxShadow + '/' + s.borderTopWidth; });
          const bare = (all) => all.every((d) => d === 'rgba(0, 0, 0, 0)/none/0px');
          const foot = drawn('.stateui-bottom-toolbar');
          return foot.length < 3 ? '' : 'foot ' + (bare(foot) ? 'bare' : 'drawn');
        })()
        """

    /// A page with groups on its top bar and the same at its foot.
    static func groupsOnBothBars() -> WebRuntime {
        WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar {
                        ToolbarGroup {
                            ToolbarButton("Save")
                            ToolbarButton("Add")
                        }
                    }
                    .toolbar(.bottom) {
                        ToolbarGroup {
                            ToolbarButton("Bold")
                            ToolbarButton("Italic")
                        }
                        ToolbarButton("Print")
                    }
            } destination: { _ in Text("Pushed") }
        }
    }

    /// A DESKTOP'S FOOT STANDS ITS BUTTONS BARE: at rest no button or group of the bar at a page's foot draws a fill or
    /// an edge - each lit under the pointer - in the Web's own look for a bar's buttons, as the top bar's stand.
    func testADesktopsFootStandsItsButtonsBare() throws {
        let host = Self.groupsOnBothBars()
        host.settle { (try? WebBrowser.evaluate(Self.grounds, on: 0))?.hasPrefix("foot") == true }
        XCTAssertEqual(try WebBrowser.evaluate(Self.grounds, on: 0), "foot bare")
    }
}
