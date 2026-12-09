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

/// A row told its width, its content's two parts a spacer apart.
private struct WideRowPage: View {
    var body: some View {
        VStack {
            Button("My account") {}.width(300).content {
                HStack {
                    Text("My account")
                    Spacer()
                    Text("Open")
                }
            }
        }
        .horizontalAlignment(.start)
    }
}

/// A button wearing a look of its words' own, holding a text - and the same text on the page beside it.
private struct LookPage: View {
    var body: some View {
        VStack {
            Button("My account") {}
                .fontSize(22)
                .fontWeight(.bold)
                .textColor(.red)
                .letterSpacing(2)
                .content { Text("Inside") }
            Text("Outside")
        }
        .horizontalAlignment(.start)
    }
}

/// A row choosing a sorting: a menu's button, or a button with a click of its own and the menu apart.
private struct SortPage: View {
    let splits: Bool

    var body: some View {
        VStack {
            if splits {
                Button("Sort") {}.id("row").width(240).menu { Button("By name") {} }.content { self.parts }
            } else {
                Menu("Sort") { Button("By name") {} }.id("row").width(240).content { self.parts }
            }
        }
        .horizontalAlignment(.start)
    }

    private var parts: Stack {
        HStack {
            Text("Sort")
            Spacer()
            Text("By name")
        }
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

    /// THE CONTENT TAKES THE ROOM THE BUTTON IS GIVEN: a button wider than its content asks stands its content's
    /// layout across its whole inside, the same room at both edges, so a spacer in it has the room to give.
    func testTheContentTakesTheRoomTheButtonIsGiven() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { WideRowPage() }
        for _ in 0..<5 { host.step() }
        let button = try XCTUnwrap(host.views(WebButtonView.self).first)
        let layout = try XCTUnwrap(button.contentLayout)

        XCTAssertEqual(try box(button, "width"), 300, accuracy: 1)
        let own = "(() => { const s = getComputedStyle(e); return parseFloat(s.paddingLeft) + parseFloat(s.borderLeftWidth); })()"
        let room = try XCTUnwrap(WebBrowser.number(own, on: button.node))
        XCTAssertEqual(try box(layout, "left") - box(button, "left"), room, accuracy: 1, "from the button's own room")
        XCTAssertEqual(try box(button, "right") - box(layout, "right"), room, accuracy: 1, "to the same room at its far edge")
        XCTAssertEqual(try box(layout, "width"), 300 - 2 * room, accuracy: 1, "the content across the whole inside")
    }

    /// THE CONTENT WEARS NONE OF THE BUTTON'S WORDS' LOOK: the browser hands an element's font, color and alignment
    /// down to what stands in it, and a button's are its words' - a text in its content reads as the same text on
    /// the page does, whatever the button wears.
    func testTheContentWearsNoneOfTheButtonsWordsLook() throws {
        WebRuntime.shared?.finish()
        let host = WebRuntime.running { LookPage() }
        for _ in 0..<5 { host.step() }
        let texts = host.views(WebTextView.self)
        let read = "(() => { const s = getComputedStyle(e); return [s.fontSize, s.fontWeight, s.fontStyle, s.fontFamily, "
            + "s.color, s.letterSpacing, s.lineHeight, s.textAlign, s.textTransform].join(' | '); })()"
        func look(_ words: String) throws -> String {
            let view = try XCTUnwrap(try texts.first { try WebBrowser.evaluate("e.textContent.trim()", on: $0.node) == words })
            return try XCTUnwrap(WebBrowser.evaluate(read, on: view.node))
        }

        XCTAssertEqual(try look("Inside"), try look("Outside"))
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
    /// A MENU'S BUTTON AND A SPLIT STAND THEIR CONTENT BESIDE THEIR ARROW: the content's layout takes the button's
    /// inside up to the mark saying its click opens a menu, or - a split - fills the split's button beside its arrow.
    func testAMenusButtonAndASplitStandTheirContentBesideTheirArrow() throws {
        for splits in [false, true] {
            WebRuntime.shared?.finish()
            let host = WebRuntime.running { SortPage(splits: splits) }
            for _ in 0..<5 { host.step() }
            let button = try XCTUnwrap(host.views(WebButtonView.self).first)
            let layout = try XCTUnwrap(button.contentLayout)

            XCTAssertEqual(try box(button, "width"), 240, accuracy: 1)
            XCTAssertGreaterThan(try box(layout, "width"), 150, "the content across the button's inside (splits: \(splits))")
            if let arrow = button.arrow {
                XCTAssertLessThanOrEqual(try box(layout, "right"), try box(arrow, "left") + 0.5, "the content clear of the arrow")
                XCTAssertEqual(try box(arrow, "right"), try box(button, "right"), accuracy: 1, "the arrow at the far edge")
            } else {
                XCTAssertEqual(try WebBrowser.evaluate("e.getAttribute('data-menu') ?? ''", on: button.node), "opens")
                let mark = "(() => parseFloat(getComputedStyle(e, '::after').width) || 0)()"
                XCTAssertGreaterThan(try XCTUnwrap(WebBrowser.number(mark, on: button.node)), 0, "the mark after its content")
                XCTAssertLessThan(try box(layout, "right"), try box(button, "right") - 8, "the mark's room kept clear")
            }
        }
    }
}
