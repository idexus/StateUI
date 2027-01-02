// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The page under a phone's browser bar: a browser that lays its bar over the foot of the page paints there what
/// stands in the page, and nothing fixed to it. The tests mark the page as the relay marks it in such a browser and
/// say how deep the bar is. The browser lays out, so the suite runs it in a browser (the stateui tool's
/// `WebSuite.inBrowser`).
/// Design: docs/design/platforms/web/pages.md#under-the-browsers-bar
@MainActor
final class WebCoveredFootTests: XCTestCase {
    private let bar = 100.0

    override func setUp() async throws {
        WebTestLoop.started
        try WebBrowser.run("""
            document.documentElement.dataset.covered = '';
            document.documentElement.style.setProperty('--stateui-covered', '\(Int(bar))px')
            """)
    }

    override func tearDown() async throws {
        WebRuntime.shared?.finish()
        WebBrowser.ask([("density", .number(1))])
        try WebBrowser.run("""
            delete document.documentElement.dataset.covered;
            document.documentElement.style.removeProperty('--stateui-covered')
            """)
    }

    private func bottom(_ element: String) throws -> Double {
        try XCTUnwrap(WebBrowser.number("\(element).getBoundingClientRect().bottom", on: 0), element)
    }

    private func visible() throws -> Double { try XCTUnwrap(WebBrowser.number("innerHeight", on: 0)) }

    private func node(_ id: String, in host: WebRuntime) -> Int32? {
        (host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view?.node
    }

    /// ROWS RUN UNDER THE BAR, THE LAST STOPS CLEAR OF IT: the window reaches as deep as the bar covers, in the page
    /// rather than fixed to it, and the depth is the foot of the safe area - a scroller let under it runs there, and an
    /// inset along the foot stands on the bar.
    func testRowsRunUnderTheBarAndStopClearOfIt() throws {
        let host = WebRuntime.running {
            ScrollView { Text("Rows").height(3000) }.id("rows")
                .ignoresSafeArea(.vertical)
                .safeAreaInset(edge: .bottom) { Text("Foot").height(40).id("foot") }
        }
        host.settle { self.node("foot", in: host) != nil && self.node("rows", in: host) != nil }
        let (rows, foot) = (try XCTUnwrap(node("rows", in: host)), try XCTUnwrap(node("foot", in: host)))
        let place = { (node: Int32) in try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().bottom", on: node)) }

        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(document.querySelector('.stateui-window')).position", on: 0),
                       "absolute", "what is fixed to the page is not painted under the bar")
        XCTAssertEqual(try bottom("document.querySelector('.stateui-window')"), try visible() + bar, accuracy: 0.5)
        host.settle { (try? place(foot)).map { abs($0 - ((try? self.visible()) ?? 0)) < 0.5 } == true }
        XCTAssertEqual(try place(rows), try visible() + bar, accuracy: 0.5, "the rows run under the bar")
        XCTAssertEqual(try place(foot), try visible(), accuracy: 0.5, "the foot stands on it")
        XCTAssertEqual(try XCTUnwrap(WebBrowser.clear(.bottom, of: rows)), bar + 40, accuracy: 0.5, "the last row clear of both")
    }

    /// A page that lets nothing under stands clear of the bar whole, and the keyboard stands over the bar's own depth.
    func testAPageStandsClearOfTheBarAndTheKeyboard() throws {
        let host = WebRuntime.running {
            Grid { Rectangle().fill(.red).id("fill") }
        }
        host.settle { self.node("fill", in: host) != nil }
        let fill = try XCTUnwrap(node("fill", in: host))
        let place = { try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().bottom", on: fill)) }
        XCTAssertEqual(try place(), try visible(), accuracy: 0.5)

        try WebBrowser.run("document.documentElement.style.setProperty('--stateui-keyboard', '250px')")
        defer { _ = try? WebBrowser.run("document.documentElement.style.removeProperty('--stateui-keyboard')") }
        host.settle { (try? place()).map { abs($0 - ((try? self.visible()) ?? 0) + 250) < 0.5 } == true }
        XCTAssertEqual(try place(), try visible() - 250, accuracy: 0.5)
    }

    /// A PHONE'S SHEET REACHES THE SCREEN'S FOOT AND ITS SHADE WITH IT, its words clear of the bar.
    func testAPhonesSheetAndItsShadeReachUnderTheBar() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(390))])
        let shown = State(wrappedValue: true)
        let host = WebRuntime.running {
            Text("Beneath").sheet(isPresented: shown.projectedValue) { Grid { Rectangle().fill(.red).id("fill") } }
        }
        let sheet = "document.querySelector('dialog.stateui-sheet[open]')"
        host.settle { (try? WebBrowser.truth("!!\(sheet)", on: 0)) == true }
        try WebBrowser.run("\(sheet).getAnimations().forEach((a) => a.finish())")

        XCTAssertEqual(try bottom(sheet), try visible() + bar, accuracy: 0.5)
        XCTAssertEqual(try XCTUnwrap(WebBrowser.number("\(sheet).getBoundingClientRect().top", on: 0)), 48, accuracy: 0.5,
                       "its top where a phone's sheet has it")
        let fill = try XCTUnwrap(node("fill", in: host))
        XCTAssertEqual(try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().bottom", on: fill)), try visible(), accuracy: 0.5)
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(\(sheet), '::backdrop').height", on: 0),
                       "\(Int(try visible() + bar))px")
    }

    /// A FIELD THE KEYBOARD WOULD COVER STAYS WHERE THE BROWSER SHOWS IT: while the user types, the page is the browser's
    /// to move, and it goes back as the field lets go.
    func testThePageIsTheBrowsersWhileTheUserTypes() throws {
        let host = WebRuntime.running { VStack { TextField(State(wrappedValue: "").projectedValue).id("low") } }
        host.settle { self.node("low", in: host) != nil }
        let field = try XCTUnwrap(node("low", in: host))
        try WebBrowser.run("e.focus({ preventScroll: true })", on: field)
        try WebBrowser.run("scrollTo(0, 60)")
        for _ in 0..<6 { host.step() }
        XCTAssertEqual(try WebBrowser.number("scrollY", on: 0), 60, "the field the browser showed went back under the keyboard")

        try WebBrowser.run("e.blur()", on: field)
        host.settle { (try? WebBrowser.truth("scrollY === 0 && document.documentElement.dataset.cut === undefined", on: 0)) == true }
        XCTAssertEqual(try WebBrowser.number("scrollY", on: 0), 0, "the page stayed moved with no one typing")
    }

    /// THE PAGE COMES BACK THOUGH THE BROWSER REFUSES TO SCROLL IT, as iOS does once its keyboard has gone: by leaving the
    /// field, and by a press on the browser's own bar, which takes the keyboard and leaves the field the active element.
    func testThePageComesBackFromTheKeyboardByItself() throws {
        for (left, way) in [("e.blur()", "the field left"),
                            ("document.hasFocus = () => false; window.dispatchEvent(new Event('blur'))", "the browser's bar pressed")] {
            WebRuntime.shared?.finish()
            let host = WebRuntime.running { VStack { TextField(State(wrappedValue: "").projectedValue).id("low") } }
            host.settle { self.node("low", in: host) != nil }
            let field = try XCTUnwrap(node("low", in: host))
            try WebBrowser.run("e.focus({ preventScroll: true })", on: field)
            try WebBrowser.run("scrollTo(0, 60)")
            for _ in 0..<6 { host.step() }
            XCTAssertEqual(try WebBrowser.number("scrollY", on: 0), 60, way)

            try WebBrowser.run("window.scrolls = window.scrollTo; window.scrollTo = () => {}; \(left)", on: field)
            defer { _ = try? WebBrowser.run("window.scrollTo = window.scrolls; delete document.hasFocus") }
            host.settle { (try? WebBrowser.truth("scrollY === 0 && document.documentElement.dataset.cut === undefined", on: 0)) == true }
            XCTAssertEqual(try WebBrowser.number("scrollY", on: 0), 0, "\(way): the page stayed moved with no one typing")
            XCTAssertEqual(try bottom("document.querySelector('.stateui-window')"), try visible() + bar, accuracy: 0.5, way)
        }
    }

    /// THE PAGE ITSELF NEVER MOVES OTHERWISE: what the browser would scroll into sight - a dialog shown, a button
    /// focused - moves its own scroller, and the window stands where it stood.
    func testThePageItselfNeverMoves() throws {
        let host = WebRuntime.running { ScrollView { Text("Rows").height(3000) } }
        host.step()
        try WebBrowser.run("scrollTo(0, 60)")
        host.settle { (try? WebBrowser.number("scrollY", on: 0)) == 0 }
        XCTAssertEqual(try WebBrowser.number("scrollY", on: 0), 0)
        XCTAssertEqual(try WebBrowser.evaluate("getComputedStyle(document.body).overflowY", on: 0), "hidden")
    }
}
