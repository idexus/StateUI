// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIWeb
import XCTest

/// A view's menu a held finger opens, as a phone's browser holds one: the long press is the menu's - none of the view's
/// words chosen by it - and the finger lifting is no touch beside the menu, which stays until one comes.
@MainActor
final class WebLongPressMenuTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testAMenuAHeldFingerOpensStaysAsTheFingerLifts() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Text("Weekly notes").padding(20).contextMenu { Button("Archive") }
            }
        }
        host.step()
        let words = "[...document.querySelectorAll('*')].find((e) => e.children.length === 0 "
            + "&& e.textContent === 'Weekly notes')"
        let middle = try XCTUnwrap(place(of: words), "the view with the menu")

        touch("touchStart", [middle])
        settle(host) { self.menuShows }
        XCTAssertTrue(menuShows, "the long press opened the menu")
        touch("touchEnd", [])
        for _ in 0..<10 {
            host.step()
            WebBrowser.pause()
        }

        XCTAssertTrue(menuShows, "the menu stays as the finger that opened it lifts")
        XCTAssertEqual(
            try WebBrowser.evaluate("getComputedStyle(\(words)).userSelect", on: 0), "none",
            "the long press chooses none of the view's words")
        touch("touchStart", [Point(x: 4, y: 4)])
        touch("touchEnd", [])
        settle(host) { !self.menuShows }
        XCTAssertFalse(menuShows, "a touch beside it closes it")
        host.finish()
    }

    /// A view let go of while the menu its held finger opened stands takes off what the menu hung on the page: the
    /// touch beside it and the Escape that would close it.
    func testAViewLetGoOfUnderItsLongPressMenuLeavesNothingOnThePage() throws {
        WebRuntime.shared?.finish()
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running {
            VStack {
                if shown.wrappedValue { Text("Weekly notes").padding(20).contextMenu { Button("Archive") } }
            }
        }
        host.step()
        let words = "[...document.querySelectorAll('*')].find((e) => e.children.length === 0 "
            + "&& e.textContent === 'Weekly notes')"
        let middle = try XCTUnwrap(place(of: words), "the view with the menu")
        // What the page hears a press or a key by, ahead of its elements, counted as it is hung and taken off.
        try WebBrowser.run("""
            const [add, remove] = [document.addEventListener, document.removeEventListener];
            const counts = (type, options) => (type === 'pointerdown' || type === 'keydown') && options === true;
            window.stateuiCounted = { add, remove, hung: 0 };
            document.addEventListener = function (type, handler, options) {
              if (counts(type, options)) stateuiCounted.hung += 1;
              return add.call(this, type, handler, options);
            };
            document.removeEventListener = function (type, handler, options) {
              if (counts(type, options)) stateuiCounted.hung -= 1;
              return remove.call(this, type, handler, options);
            };
            """)
        defer {
            try? WebBrowser.run("""
                document.addEventListener = stateuiCounted.add;
                document.removeEventListener = stateuiCounted.remove;
                """)
        }

        touch("touchStart", [middle])
        settle(host) { self.menuShows }
        touch("touchEnd", [])
        for _ in 0..<5 {
            host.step()
            WebBrowser.pause()
        }
        XCTAssertTrue(menuShows, "the long press opened the menu")
        XCTAssertEqual(try WebBrowser.number("stateuiCounted.hung", on: 0), 2, "a touch beside it and Escape")

        shown.wrappedValue = false
        for _ in 0..<5 {
            host.step()
            WebBrowser.pause()
        }

        XCTAssertFalse(menuShows, "the menu went with its view")
        XCTAssertEqual(try WebBrowser.number("stateuiCounted.hung", on: 0), 0, "nothing hears the page for it")
        host.finish()
    }

    /// A held finger on a button whose click opens its menu opens its context menu: the click is the menu's, the
    /// asking the context menu's.
    func testAHeldFingerOnAMenusButtonOpensItsContextMenu() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running {
            VStack {
                Menu("Share") { Button("Mail") {} }.contextMenu { Button("Copy") {} }
            }
        }
        host.step()
        let middle = try XCTUnwrap(place(of: "document.querySelector('[data-menu=\"opens\"]')"), "the menu's button")

        touch("touchStart", [middle])
        settle(host) { self.menuShows }
        let shown = "document.querySelector('.stateui-menu:popover-open')?.textContent.trim() ?? ''"
        XCTAssertEqual(try WebBrowser.evaluate(shown, on: 0), "Copy", "its context menu")
        // The finger lifted and a touch beside, so no finger stays down for the next test.
        touch("touchEnd", [])
        touch("touchStart", [Point(x: 4, y: 4)])
        touch("touchEnd", [])
        settle(host) { !self.menuShows }
        host.finish()
    }

    /// Whether a menu stands over the page.
    private var menuShows: Bool {
        (try? WebBrowser.truth("document.querySelector('.stateui-menu:popover-open') !== null", on: 0)) ?? false
    }

    /// The middle of what `found` finds, in the window.
    private func place(of found: String) throws -> Point? {
        let middle = try WebBrowser.evaluate(
            "((t) => { if (!t) return ''; const r = t.getBoundingClientRect(); "
                + "return [r.x + r.width / 2, r.y + r.height / 2].join(','); })(\(found))", on: 0) ?? ""
        let point = middle.split(separator: ",").compactMap { Double($0) }
        return point.count == 2 ? Point(x: point[0], y: point[1]) : nil
    }

    /// The browser's touch of `type`, its fingers at `points`.
    private func touch(_ type: String, _ points: [Point]) {
        WebBrowser.ask([("touch", .words(type)), ("points", .points(points))])
    }

    /// Steps the page until `done`, a few seconds at most.
    private func settle(_ host: WebRuntime, until done: () -> Bool) {
        for _ in 0..<100 {
            guard !done() else { break }
            host.step()
            WebBrowser.pause()
        }
    }
}
