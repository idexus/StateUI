// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// A disabled view's context menu: asking for it opens it with every entry disabled - nothing in it can act - and its
/// entries take input again once the view is enabled.
@MainActor
final class WebDisabledMenuTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testADisabledSplitsContextMenuOpensDimmed() throws {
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
        XCTAssertTrue(menuShows, "a disabled view's context menu opens")
        XCTAssertEqual(entriesDisabled, [true], "every entry dimmed")
        closeMenu(host)

        enabled.wrappedValue = true
        host.step()
        askForMenu(host)
        XCTAssertEqual(entriesDisabled, [false], "enabled, its entries take input")
        host.finish()
    }

    func testADisabledViewsContextMenuOpensDimmed() throws {
        WebRuntime.shared?.finish()
        let enabled = State(wrappedValue: false)
        let host = WebRuntime.running {
            VStack {
                Text("Weekly notes").padding(20).contextMenu { Button("Archive") }.isEnabled(enabled.projectedValue)
            }
        }
        host.step()

        askForMenu(host, on: "Weekly notes")
        XCTAssertTrue(menuShows, "a disabled view's context menu opens")
        XCTAssertEqual(entriesDisabled, [true], "every entry dimmed")
        closeMenu(host)

        enabled.wrappedValue = true
        host.step()
        askForMenu(host, on: "Weekly notes")
        XCTAssertEqual(entriesDisabled, [false], "enabled, its entries take input")
        host.finish()
    }

    /// Whether a menu stands open on the page.
    private var menuShows: Bool {
        (try? WebBrowser.truth("document.querySelector('.stateui-menu:popover-open') !== null", on: 0)) ?? false
    }

    /// Whether each entry of the open menu is disabled, in its order; none while no menu is open.
    private var entriesDisabled: [Bool] {
        let entries = "[...(document.querySelector('.stateui-menu:popover-open')?.querySelectorAll('[role=menuitem]') ?? [])]"
        let read = try? WebBrowser.evaluate("\(entries).map((e) => e.disabled).join(',')", on: 0)
        return (read ?? "").split(separator: ",").map { $0 == "true" }
    }

    /// Takes the open menu down.
    private func closeMenu(_ host: WebRuntime) {
        try? WebBrowser.run("document.querySelector('.stateui-menu:popover-open')?.hidePopover()", on: 0)
        host.step()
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

    /// The arrow of a split button on a bar opens nothing while the button cannot be chosen, as on a page.
    func testADisabledBarSplitsArrowOpensNothing() throws {
        let enabled = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            VStack {
                Toolbar {
                    Button("Save") {}
                        .menu { Button("As PDF") {} }
                        .isEnabled(enabled.projectedValue)
                }
                .width(340)
            }
        }
        defer { host.finish() }

        let bar = try XCTUnwrap(host.views(WebBottomToolbar.self).first)
        let button = try XCTUnwrap(bar.buttons.values.first)
        XCTAssertTrue(try WebBrowser.truth(
            "e.disabled && !!e.querySelector('.stateui-split-arrow')",
            on: button.node))

        let arrow = "e.querySelector('.stateui-split-arrow').click()"
        try WebBrowser.run(arrow, on: button.node)
        host.step()
        XCTAssertFalse(menuShows, "a disabled bar item's arrow opened its menu")
        if menuShows { closeMenu(host) }

        enabled.wrappedValue = true
        host.settle {
            (try? WebBrowser.truth("!e.disabled", on: button.node)) == true
        }
        try WebBrowser.run(arrow, on: button.node)
        host.settle { self.menuShows }
        XCTAssertTrue(menuShows)
        closeMenu(host)
    }
}
