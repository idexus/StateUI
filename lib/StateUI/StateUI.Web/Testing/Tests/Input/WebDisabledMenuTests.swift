// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// A disabled view's context menu: nothing in it could act, so asking for it opens nothing - as UIKit, Android, WinUI
/// and GTK answer - and it opens again once the view is enabled.
@MainActor
final class WebDisabledMenuTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testADisabledSplitsContextMenuOpensNothing() throws {
        WebRuntime.shared?.finish()
        let enabled = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                Button("Export") {}
                    .menu { Button("As PDF") {} }
                    .contextMenu { Button("Copy") {} }
                    .isEnabled(enabled.projectedValue)
            }
        }
        host.step()

        askForMenu(host)
        XCTAssertFalse(menuShows, "a disabled view's context menu opens nothing")

        enabled.wrappedValue = true
        host.step()
        askForMenu(host)
        XCTAssertTrue(menuShows, "enabled, the asking opens it")
        host.finish()
    }

    func testADisabledViewsContextMenuOpensNothing() throws {
        WebRuntime.shared?.finish()
        let enabled = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                Text("Weekly notes").padding(20).contextMenu { Button("Archive") }.isEnabled(enabled.projectedValue)
            }
        }
        host.step()

        askForMenu(host, on: "Weekly notes")
        XCTAssertFalse(menuShows, "a disabled view's context menu opens nothing")

        enabled.wrappedValue = true
        host.step()
        askForMenu(host, on: "Weekly notes")
        XCTAssertTrue(menuShows, "enabled, the asking opens it")
        host.finish()
    }

    /// Whether a menu stands open on the page.
    private var menuShows: Bool {
        (try? WebBrowser.truth("document.querySelector('.stateui-menu:popover-open') !== null", on: 0)) ?? false
    }

    /// The browser's own asking for a menu on the innermost element worded `words` - the other mouse button - then
    /// the page stepped until a menu stands, a few seconds at most.
    private func askForMenu(_ host: WebRuntime, on words: String = "Export") {
        try? WebBrowser.run("""
            const target = [...document.querySelectorAll('*')].reverse()
              .find((e) => e.textContent.trim() === '\(words)' && e.getBoundingClientRect().width > 0);
            const r = target.getBoundingClientRect();
            target.dispatchEvent(new MouseEvent('contextmenu', {
              bubbles: true, cancelable: true, button: 2, clientX: r.x + r.width / 2, clientY: r.y + r.height / 2 }));
            """, on: 0)
        for _ in 0..<20 {
            guard !menuShows else { break }
            host.step()
            WebBrowser.pause()
        }
    }
}
