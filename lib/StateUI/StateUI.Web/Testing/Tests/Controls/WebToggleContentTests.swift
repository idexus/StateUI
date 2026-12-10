// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// A setting's row: its words and a detail where a toggle's words stand, its switch or its box beside them.
private struct SettingPage: View {
    let kind: ToggleKind
    let on: State<Bool>

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue).kind(kind).width(300).content {
                VStack {
                    Text("Notifications")
                    Text("Sound and badge")
                }
            }
        }
        .horizontalAlignment(.start)
    }
}

/// A toggle of `kind` read right to left, its content two words in a row.
private struct RightToLeftPage: View {
    let kind: ToggleKind

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: false).kind(kind).content {
                HStack {
                    Text("first")
                    Text("second")
                }
                .spacing(8)
            }
        }
        .horizontalAlignment(.start)
        .layoutDirection(.rightToLeft)
    }
}

/// A toggle holding content stands it in its label where its words stand, its switch or its box beside, and a click
/// on it is the label's, which turns the toggle.
/// Design: docs/design/host/layout.md#a-toggles-content
@MainActor
final class WebToggleContentTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    private func running(_ kind: ToggleKind) -> (host: WebRuntime, on: State<Bool>) {
        WebRuntime.shared?.finish()
        let on = State(wrappedValue: false)
        let host = WebRuntime.running { SettingPage(kind: kind, on: on) }
        for _ in 0..<5 { host.step() }
        return (host, on)
    }

    private func box(_ view: WebDOMView, _ side: String) throws -> Double {
        try WebBrowser.number("e.getBoundingClientRect().\(side)", on: view.node) ?? 0
    }

    /// The tag of the element the browser hands a click at the middle of `view`.
    private func hit(at view: WebDOMView) throws -> String? {
        try WebBrowser.evaluate("""
            (() => { const r = e.getBoundingClientRect();
              const h = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
              return h ? h.tagName.toLowerCase() : 'none'; })()
            """, on: view.node)
    }

    /// A SWITCH STANDS ITS CONTENT BEFORE IT AND A BOX AFTER IT, in the label in place of its words, which name it.
    func testTheContentStandsWhereItsWordsStand() throws {
        for kind in [ToggleKind.switch, .checkbox] {
            let (host, _) = running(kind)
            let toggle = try XCTUnwrap(host.views(WebToggleView.self).first)
            let layout = try XCTUnwrap(toggle.contentLayout)
            let input = try WebBrowser.number("e.querySelector('input').getBoundingClientRect().left", on: toggle.node) ?? 0
            let inputRight = try WebBrowser.number("e.querySelector('input').getBoundingClientRect().right", on: toggle.node) ?? 0

            XCTAssertEqual(try box(toggle, "width"), 300, accuracy: 1, "\(kind)")
            XCTAssertGreaterThan(try box(layout, "width"), 200, "\(kind): the content takes the room")
            if kind == .switch {
                XCTAssertLessThanOrEqual(try box(layout, "right"), input + 1, "the content before the switch")
            } else {
                XCTAssertGreaterThanOrEqual(try box(layout, "left"), inputRight - 1, "the content after the box")
            }
            XCTAssertEqual(try WebBrowser.evaluate("e.querySelector(':scope > span').hidden ? 'hidden' : 'shown'", on: toggle.node),
                           "hidden", "\(kind): no words of its own")
        }
    }

    /// A CLICK ON THE CONTENT TURNS IT ONCE: the browser hands a click on the content to the label - the content takes
    /// no pointer - whose click turns the toggle.
    func testAClickOnTheContentTurnsItOnce() throws {
        for kind in [ToggleKind.switch, .checkbox] {
            let (host, on) = running(kind)
            let toggle = try XCTUnwrap(host.views(WebToggleView.self).first)
            let layout = try XCTUnwrap(toggle.contentLayout)
            XCTAssertEqual(try hit(at: layout), "label", "\(kind): the hand on the content is the label's")

            _ = try WebBrowser.evaluate("""
                (() => { const r = e.getBoundingClientRect();
                  document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2).click(); return ''; })()
                """, on: layout.node)
            for _ in 0..<5 { host.step() }
            XCTAssertTrue(on.wrappedValue, "\(kind): turned once")
        }
    }

    /// READ RIGHT TO LEFT ITS CONTENT IS MIRRORED ONCE: the row's first words at the reading's start, the right.
    func testRightToLeftItsContentIsMirroredOnce() throws {
        for kind in [ToggleKind.switch, .checkbox, .button] {
            WebRuntime.shared?.finish()
            let host = WebRuntime.running { RightToLeftPage(kind: kind) }
            for _ in 0..<5 { host.step() }
            let words = { (said: String) in
                host.views(WebTextView.self).first { (try? WebBrowser.evaluate("e.textContent", on: $0.node)) == said }
            }
            let (first, second) = (try XCTUnwrap(words("first"), "\(kind)"), try XCTUnwrap(words("second"), "\(kind)"))
            XCTAssertGreaterThan(try box(first, "left"), try box(second, "left"), "\(kind): the first words at the right")
        }
    }

    /// A TOGGLE'S BUTTON STANDS ITS CONTENT AS ITS FACE, in place of its words, and takes the hand on it.
    func testAToggleButtonStandsItsContentAsItsFace() throws {
        let (host, on) = running(.button)
        let button = try XCTUnwrap(host.views(WebToggleButtonView.self).first)
        let layout = try XCTUnwrap(button.contentLayout)
        XCTAssertEqual(try WebBrowser.evaluate("e.getAttribute('aria-label') ?? ''", on: button.node), "Notifications")
        XCTAssertEqual(try hit(at: layout), "button", "the hand on its content is the button's")
        _ = try WebBrowser.evaluate("(() => { e.click(); return ''; })()", on: button.node)
        for _ in 0..<5 { host.step() }
        XCTAssertTrue(on.wrappedValue, "turned once")
    }
}
