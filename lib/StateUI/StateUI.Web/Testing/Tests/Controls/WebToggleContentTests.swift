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
    var enabled = true

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: on.projectedValue) {
                VStack {
                    Text("Notifications")
                    Text("Sound and badge")
                }
            }
            .kind(kind)
            .width(300)
            .isEnabled(enabled)
        }
        .alignment(horizontal: .start)
    }
}

/// A toggle of `kind` - or a link where `kind` is nil - whose words wear a look of their own, its content the words a
/// page shows beside it.
private struct ContentLookPage: View {
    let kind: ToggleKind?

    var body: some View {
        VStack {
            if let kind {
                Toggle("Notifications", isOn: false) { VStack { Text("Inside").alignment(horizontal: .start) } }.kind(kind)
                    .font(.size(22).weight(.bold)).textColor(.red)
            } else {
                Link("Documentation", address: "https://example.com") { VStack { Text("Inside").alignment(horizontal: .start) } }
                    .textColor(.red)
            }
            Text("Outside").alignment(horizontal: .start)
        }
        .alignment(horizontal: .start)
    }
}

/// A toggle of `kind` read right to left, its content two words in a row.
private struct RightToLeftPage: View {
    let kind: ToggleKind

    var body: some View {
        VStack {
            Toggle("Notifications", isOn: false) {
                HStack {
                    Text("first")
                    Text("second")
                }
                .spacing(8)
            }
            .kind(kind)
        }
        .alignment(horizontal: .start)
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

    private func running(_ kind: ToggleKind, enabled: Bool = true) -> (host: WebRuntime, on: State<Bool>) {
        WebRuntime.shared?.finish()
        let on = State(wrappedValue: false)
        let host = WebRuntime.running { SettingPage(kind: kind, on: on, enabled: enabled) }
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

    /// A CLICK ON A DISABLED TOGGLE'S CONTENT TURNS NOTHING: the browser hands it to the label or the button, whose
    /// disabled control it turns not.
    func testAClickOnADisabledTogglesContentTurnsNothing() throws {
        for kind in [ToggleKind.switch, .checkbox, .button] {
            let (host, on) = running(kind, enabled: false)
            let layout = try XCTUnwrap(
                kind == .button ? host.views(WebToggleButtonView.self).first?.contentLayout
                    : host.views(WebToggleView.self).first?.contentLayout, "\(kind)")
            _ = try WebBrowser.evaluate("""
                (() => { const r = e.getBoundingClientRect();
                  const h = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
                  if (h) h.click(); return ''; })()
                """, on: layout.node)
            for _ in 0..<5 { host.step() }
            XCTAssertFalse(on.wrappedValue, "\(kind): a disabled toggle turns not")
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

    /// A TOGGLE'S OR A LINK'S CONTENT WEARS NONE OF ITS WORDS' LOOK: what the browser hands down from the control to
    /// what stands in it reaches no content - its words read as the page's own.
    func testTheContentWearsNoneOfItsWordsLook() throws {
        for kind in [ToggleKind.switch, .checkbox, .button, nil] {
            WebRuntime.shared?.finish()
            let host = WebRuntime.running { ContentLookPage(kind: kind) }
            for _ in 0..<5 { host.step() }
            let texts = host.views(WebTextView.self)
            let read = "(() => { const s = getComputedStyle(e); return [s.fontSize, s.fontWeight, s.fontStyle, s.fontFamily, "
                + "s.color, s.letterSpacing, s.textDecorationLine, s.textTransform].join(' | '); })()"
            func look(_ words: String) throws -> String {
                let view = try XCTUnwrap(try texts.first { try WebBrowser.evaluate("e.textContent.trim()", on: $0.node) == words })
                return try XCTUnwrap(WebBrowser.evaluate(read, on: view.node))
            }
            XCTAssertEqual(try look("Inside"), try look("Outside"), "\(kind.map { "\($0)" } ?? "link")")
            // A line under a link's words is drawn under all it holds, whatever each view computes: holding content,
            // the link itself draws none.
            if kind == nil, let link = host.views(WebButtonView.self).first {
                XCTAssertEqual(
                    try WebBrowser.evaluate("getComputedStyle(e).textDecorationLine", on: link.node), "none",
                    "a link holding content draws no line of its own")
            }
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
