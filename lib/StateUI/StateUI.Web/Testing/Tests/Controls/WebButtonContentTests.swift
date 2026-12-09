// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A row of an account: its words, its detail on demand.
private struct AccountPage: View {
    let detail: State<Bool>
    let holds: State<Bool>
    let heard: Received<String>

    var body: some View {
        VStack {
            if holds.wrappedValue {
                Button("My account") { heard.values.append("clicked") }.content {
                    VStack {
                        Text("My account")
                        if detail.wrappedValue { Text("Manage your profile") }
                    }
                }
            } else {
                Button("My account") { heard.values.append("clicked") }
            }
        }
        .horizontalAlignment(.start)
    }
}

/// What a test heard, in order.
@MainActor
private final class Received<Value> {
    var values: [Value] = []
}

/// A button holding content stands it inside its own element, in place of its words, the browser measuring the
/// button by it; a click on the content is the button's. The browser lays out and raises the click, so the suite
/// runs it in a browser.
/// Design: docs/design/platforms/web/controls.md#a-buttons-content
@MainActor
final class WebButtonContentTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    private func running() -> (host: WebRuntime, detail: State<Bool>, holds: State<Bool>, heard: Received<String>) {
        WebRuntime.shared?.finish()
        let (detail, holds, heard) = (State(wrappedValue: false), State(wrappedValue: true), Received<String>())
        let host = WebRuntime.running { AccountPage(detail: detail, holds: holds, heard: heard) }
        for _ in 0..<5 { host.step() }
        return (host, detail, holds, heard)
    }

    private func box(_ view: WebDOMView, _ side: String) throws -> Double {
        try WebBrowser.number("e.getBoundingClientRect().\(side)", on: view.node) ?? 0
    }

    /// THE CONTENT STANDS INSIDE THE BUTTON IN PLACE OF ITS WORDS: the button is larger than its content by its own
    /// padding, holds no words of its own, is named by them, and grows as its content does.
    func testTheContentStandsInsideTheButtonWhichMeasuresByIt() throws {
        let (host, detail, _, _) = running()
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        let layout = try XCTUnwrap(button.contentLayout)

        XCTAssertEqual(try WebBrowser.evaluate("String(e.contains(document.querySelector('.stateui-button > div')))", on: button.node), "true")
        XCTAssertEqual(try WebBrowser.evaluate("e.getAttribute('aria-label') ?? ''", on: button.node), "My account")
        XCTAssertGreaterThan(try box(layout, "width"), 0, "the content is laid out")
        XCTAssertGreaterThan(try box(button, "width"), try box(layout, "width"), "the button's own padding round it")
        XCTAssertGreaterThan(try box(button, "height"), try box(layout, "height"))
        XCTAssertEqual(try WebBrowser.evaluate("e.textContent.trim()", on: layout.node), "My account", "the content's words alone")

        let short = try box(button, "height")
        detail.wrappedValue = true
        for _ in 0..<5 { host.step() }
        XCTAssertGreaterThan(try box(button, "height"), short + 8, "a second line of content: a taller button")
    }

    /// A CLICK ON THE CONTENT IS THE BUTTON'S: the browser's own hit at the middle of the content answers the
    /// button, and its click runs its action once.
    func testAClickOnTheContentIsTheButtons() throws {
        let (host, _, _, heard) = running()
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        let hit = "(() => { const r = e.getBoundingClientRect(); "
            + "const at = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); "
            + "return String(at === e); })()"

        XCTAssertEqual(try WebBrowser.evaluate(hit, on: button.node), "true", "the content takes no pointer")
        try WebBrowser.run("e.click()", on: button.node)
        for _ in 0..<5 { host.step() }
        XCTAssertEqual(heard.values, ["clicked"])
    }

    /// CONTENT GOING MAKES A BUTTON OF WORDS, another one.
    func testContentGoingMakesAButtonOfWords() throws {
        let (host, _, holds, _) = running()
        let made = try XCTUnwrap(host.views(WebButtonView.self).first)
        XCTAssertNotNil(made.contentLayout)

        holds.wrappedValue = false
        for _ in 0..<5 { host.step() }
        let plain = try XCTUnwrap(host.views(WebButtonView.self).first)
        XCTAssertFalse(plain === made, "made anew")
        XCTAssertNil(plain.contentLayout)
        XCTAssertEqual(try WebBrowser.evaluate("e.textContent.trim()", on: plain.node), "My account")
    }
}
