// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb
import XCTest

/// The driver measures an element where the mouse will find it: the mouse reaches the page a moment after the
/// measure, so what an animation of the page's still moves is measured once it has come. A host runs in the page, so
/// the suite runs it in a browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebDriverAimTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testAnEntryWithoutADOMParentHasNoPlaceInTheWindow() throws {
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            VStack { Text("Row").id("row") }
        }
        defer { driver.runtime?.finish() }
        let row = try XCTUnwrap(tree.root?.first(id: .named("row")))
        let view = try driver.view(of: row, reading: .layoutFrame)
        XCTAssertGreaterThan(try driver.place(of: row).height, 0)
        WebRelay.detach(view.node)
        XCTAssertThrowsError(try driver.place(of: row)) { XCTAssertTrue($0 is NotPlaced) }
    }

    func testAButtonOnASheetStillRisingIsMeasuredWhereItComesToStand() throws {
        let shows = State(wrappedValue: false)
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) {
            Text("beneath").sheet(isPresented: shows.projectedValue) {
                Button("Another") {}.id("another")
            }
        }
        defer { driver.runtime?.finish() }
        shows.wrappedValue = true
        var button: MountedElement?
        for _ in 0..<10 {
            button = tree.root?.first(id: .named("another"))
            guard button == nil else { break }
            driver.step()
        }
        let node = try driver.view(of: XCTUnwrap(button, "the sheet's button"), .activate).node
        XCTAssertFalse(try WebBrowser.truth("stateui.still(e)", on: node), "the sheet rises as it is shown")

        let measured = try driver.box(of: node)

        try WebBrowser.run("document.getAnimations().forEach((animation) => animation.finish())")
        let stands = try driver.numbers("stateui.box(e)", on: node)
        XCTAssertEqual([measured.x, measured.y], Array(stands.prefix(2)), "measured where the sheet brings it")
    }

    /// A question rises as it opens: the driver presses its answer where it comes to stand, not where the measure
    /// met it on its way - the rise made long and far here, so the two cannot be one place.
    func testAnAnswerOnAQuestionStillRisingIsPressedWhereItComesToStand() async throws {
        let said = Received<String>()
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) { AskingPage(said: said) }
        defer { driver.runtime?.finish() }
        let rise = "<style id=\"far-rise\">.stateui-question[open] { animation: far-rise 0.5s linear; } "
            + "@keyframes far-rise { from { transform: translateY(20000px); } }</style>"
        try WebBrowser.run("document.head.insertAdjacentHTML('beforeend', \(WebBrowser.quoted(rise)))")
        // What the test leaves in the page goes with it: its style, and a question nothing answered.
        defer {
            try? WebBrowser.run("document.getElementById('far-rise')?.remove()")
            try? WebBrowser.run("document.querySelectorAll('dialog.stateui-question').forEach((asked) => asked.remove())")
        }
        var ask: MountedElement?
        for _ in 0..<10 {
            ask = tree.root?.first(id: .named("ask"))
            guard ask == nil else { break }
            driver.step()
        }
        let window = try XCTUnwrap(tree.root)
        try driver.perform(.activate, on: XCTUnwrap(ask, "the page's button"))
        for _ in 0..<50 {
            guard try driver.question(over: window) == nil else { break }
            driver.step()
        }
        let answer = "document.querySelector('dialog.stateui-question[open] button[data-answer=\"accept\"]')"
        XCTAssertFalse(try WebBrowser.truth("stateui.still(\(answer))", on: 0), "the question rises as it is shown")

        try driver.perform(.answer(.accept, typing: "Ada"), on: window)
        // The handler the answer resumes is a job of its own: the test gives way for it.
        for _ in 0..<100 {
            guard said.values.isEmpty else { break }
            driver.step()
            await Task.yield()
        }
        XCTAssertEqual(said.values, ["Ada"], "the answer pressed where the question brought it")
    }

    /// The window's bar slides its columns with the sidebar by lengths of the style sheet's own, `--stateui-bar-first`:
    /// the toggle, standing in one, moves as the sidebar does, and is measured where it comes to stand.
    func testTheBarsToggleIsMeasuredWhereTheSidebarsSlideBringsIt() throws {
        let open = State(wrappedValue: true)
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) {
            SidebarView { Text("Sidebar") } detail: { Text("Detail") }.showsSidebar(open.projectedValue)
        }
        defer { driver.runtime?.finish() }
        for _ in 0..<5 { driver.step() }
        let split = try XCTUnwrap(tree.root?.first(type: SidebarViewContract.nodeType))
        let (bar, toggle) = (try driver.bar(over: split), "button:has(> [data-glyph=sidebar])")
        let shown = try driver.box(of: bar, part: toggle)

        try driver.perform(.toggle, on: split)
        for _ in 0..<10 {
            guard open.wrappedValue else { break }
            driver.step()
        }
        let measured = try driver.box(of: bar, part: toggle)

        try WebBrowser.run("document.getAnimations().forEach((animation) => animation.finish())")
        let stands = try driver.numbers("stateui.box(e.querySelector('\(toggle)'))", on: bar)
        XCTAssertGreaterThan(abs(stands[0] - shown.x), 10, "the toggle moves with the sidebar")
        XCTAssertEqual([measured.x, measured.y], Array(stands.prefix(2)), "measured where the slide brings it")
    }

    /// A CLICK WHOSE AIM NEVER LANDS IS REFUSED: the mouse clicks a button where it stands; one standing outside the
    /// window, or with something else at its middle, is clicked by no user - the driver says so, naming where the
    /// button stands and what stands there, and clicks nothing.
    func testAClickWhoseAimNeverLandsIsRefused() throws {
        let heard = Received<String>()
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            VStack {
                Button("Save") { heard.values.append("save") }.id("save")
            }
        }
        defer { driver.runtime?.finish() }
        for _ in 0..<5 { driver.step() }
        let save = try XCTUnwrap(tree.root?.first(id: .named("save")))
        let node = try driver.view(of: save, .activate).node
        // What the test changes on the page it shares is undone whatever it finds.
        defer {
            try? WebBrowser.run("e.style.position = ''; e.style.top = ''; e.style.pointerEvents = ''", on: node)
            try? WebBrowser.run("document.getElementById('cover')?.remove()")
        }
        let clicked = {
            for _ in 0..<5 { driver.step() }
            return heard.values
        }

        try driver.perform(.activate, on: save)
        XCTAssertEqual(clicked(), ["save"], "a button in the window is clicked")

        // Outside the window, where no scroll brings it.
        try WebBrowser.run("e.style.position = 'fixed'; e.style.top = '5000px'", on: node)
        XCTAssertThrowsError(try driver.perform(.activate, on: save), "outside the window") { error in
            XCTAssertTrue("\(error)".contains("outside the window"), "\(error)")
        }
        XCTAssertEqual(clicked(), ["save"], "nothing clicked outside the window")

        // In the window again, under something else.
        try WebBrowser.run("e.style.position = ''; e.style.top = ''", on: node)
        try WebBrowser.run(
            "document.body.insertAdjacentHTML('beforeend', "
                + "'<div id=\"cover\" style=\"position:fixed;inset:0;z-index:2147483647\"></div>')")
        XCTAssertThrowsError(try driver.perform(.activate, on: save), "under a cover") { error in
            XCTAssertTrue("\(error)".contains("div#cover stands there"), "\(error)")
        }
        XCTAssertEqual(clicked(), ["save"], "nothing clicked under what covers it")

        try WebBrowser.run("document.getElementById('cover')?.remove()")
        try driver.perform(.activate, on: save)
        XCTAssertEqual(clicked(), ["save", "save"], "and clicked again once nothing covers it")

        // Taking no pointer itself, it is clicked through: the click goes to what lies under it.
        try WebBrowser.run("e.style.pointerEvents = 'none'", on: node)
        XCTAssertNoThrow(try driver.perform(.activate, on: save), "a button taking no pointer")
        XCTAssertEqual(clicked(), ["save", "save"], "which hears nothing of the click")

        // Taking none and outside the window too, it is refused as any element there.
        try WebBrowser.run("e.style.position = 'fixed'; e.style.top = '5000px'", on: node)
        XCTAssertThrowsError(try driver.perform(.activate, on: save), "no pointer, outside the window") { error in
            XCTAssertTrue(error is WebDriver.MissedAim, "\(error)")
        }
    }

    /// WHAT IS CLICKED IS WHERE THE AIM FOUND IT, though it moved since it was measured: a bar takes its room a frame later.
    func testAClickLandsOnWhatMovedAfterItWasMeasured() throws {
        var clicks = 0
        let driver = WebDriver()
        defer { driver.close() }
        let tree = driver.start(clock: nil, reducesMotion: true) {
            VStack { Button("Save") { clicks += 1 }.id("save") }
        }
        let save = try XCTUnwrap(tree.root?.first(id: .named("save")))
        let node = try XCTUnwrap((save.native as? WebElement)?.view).node
        // The page moves the button away right after the driver's first measure of it, as another frame would.
        try WebBrowser.run("""
            const box = stateui.box;
            window.unmove = () => { stateui.box = box; };
            stateui.box = (t) => {
              const stood = box(t);
              if (t === e && !e.style.position) Object.assign(e.style, { position: 'fixed', left: '400px', top: '300px' });
              return stood;
            };
            """, on: node)
        defer { try? WebBrowser.run("window.unmove?.(); delete window.unmove") }
        try driver.perform(.activate, on: save)
        for _ in 0..<5 { driver.step() }
        XCTAssertEqual(clicks, 1, "the click went to where the button stood before")
    }
}

/// A page whose button asks its window for words, and says what came.
private struct AskingPage: View {
    @Environment(\.window) private var window
    let said: Received<String>

    var body: some View {
        VStack {
            Button("Rename", policy: .ignoreWhileRunning, action: ask).id("ask")
        }
    }

    private func ask() async throws {
        let typed = try await window.prompt(
            "Rename", message: "A new name", accept: "Save", cancel: "Cancel", placeholder: "Name", initialValue: "Draft")
        said.values.append(typed ?? "nothing")
    }
}
