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
                            Button("Save")
                            Button("Add")
                        }
                    }
                    .toolbar(.bottom) {
                        ToolbarGroup {
                            Button("Bold")
                            Button("Italic")
                        }
                        Button("Print")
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

    /// A LOOK THE PAGE'S BARS ARE WRITTEN WITH REACHES THE FOOT: the buttons at a page's foot stand as `barItemLook`
    /// says - rounded, on glass - and bare on a desktop only where it says nothing; a new look reaches them with
    /// their actions unchanged.
    func testALookWrittenForTheBarsReachesTheFoot() throws {
        let look = State(wrappedValue: BarItemLook.rounded)
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar(.bottom) { Button("Print") {} }
            } destination: { _ in Text("Pushed") }
            .barItemLook(look.projectedValue)
        }
        // How the foot's Print stands - on the group holding it, which draws a group's glass, or on its own: its
        // corners and whether it draws an edge.
        let print = """
            (() => {
              const b = [...document.querySelectorAll('.stateui-bottom-toolbar button')]
                .find((b) => b.innerText.trim() === 'Print' && b.getBoundingClientRect().width > 0);
              if (!b) return '';
              const s = getComputedStyle(b.closest('.stateui-bar-group') ?? b);
              return s.borderTopLeftRadius + '/' + (s.boxShadow === 'none' ? 'flat' : 'edged');
            })()
            """
        let stands = { (try? WebBrowser.evaluate(print, on: 0)) ?? "" }

        host.settle { stands() == "8px/flat" }
        XCTAssertEqual(stands(), "8px/flat", "rounded")
        look.wrappedValue = .glass
        host.settle { stands() == "999px/edged" }
        XCTAssertEqual(stands(), "999px/edged", "on glass")
        look.wrappedValue = .automatic
        host.settle { stands() == "6px/flat" }
        XCTAssertEqual(stands(), "6px/flat", "a desktop's bare, where nothing is said")
    }

    /// WORDS LONGER THAN THE FOOT'S ROOM STAND BESIDE ITS ACTIONS: on a window as narrow as a phone the words end short
    /// in an ellipsis - their whole words still said - and Save stands on the bar, nothing beyond the window or over
    /// another part.
    func testWordsLongerThanTheFootsRoomStandBesideItsActions() throws {
        WebBrowser.ask([("density", .number(3)), ("width", .number(430))])
        defer { WebBrowser.ask([("density", .number(1))]) }
        let long = String(repeating: "Synced every file in the list to the server ", count: 3)
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar(.bottom) {
                        Text("2 recent files").placement(at: .start)
                        Text(long).placement(at: .start)
                        Button("Save") {}
                        Button("Export") {}.placement(at: .overflow)
                    }
            } destination: { _ in Text("Pushed") }
        }
        // The foot's buttons and words as they stand, a crossing counted for each part beyond the window's edges or
        // over the part before it.
        let crossings = """
            (() => {
              const foot = document.querySelector('.stateui-bottom-toolbar');
              const seen = (e) => { const r = e.getBoundingClientRect(); return r.width > 0 && !e.closest('[hidden]'); };
              const parts = [...foot.querySelectorAll('button, .stateui-bar-label')]
                .filter((e) => seen(e) && !e.parentElement.closest('button')).map((e) => e.getBoundingClientRect())
                .sort((a, b) => a.left - b.left);
              return parts.filter((r, i) => r.left < -0.5 || r.right > window.innerWidth + 0.5
                || (i > 0 && r.left < parts[i - 1].right - 0.5)).length;
            })()
            """
        let saveShown = """
            [...document.querySelectorAll('.stateui-bottom-toolbar button')].some((b) => b.innerText.trim() === 'Save'
              && b.getBoundingClientRect().width > 0 && !b.closest('[hidden]'))
            """
        let said = "[...document.querySelectorAll('.stateui-bottom-toolbar .stateui-bar-label')].map((l) => l.textContent).join('|')"
        host.settle { (try? WebBrowser.evaluate(said, on: 0))?.contains("2 recent files") == true }
        host.settle { (try? WebBrowser.number(crossings, on: 0)) == 0 }

        XCTAssertEqual(try WebBrowser.number(crossings, on: 0), 0, "nothing beyond the window or over another part")
        XCTAssertEqual(try WebBrowser.evaluate("String(\(saveShown))", on: 0), "true", "Save on the bar")
        XCTAssertEqual(try WebBrowser.evaluate(said, on: 0), "2 recent files|" + long, "their whole words said")
    }

    /// ROOM AT THE FOOT IS THE BAR'S OWN: flexible room takes the foot's free room, so B stands far from A, and fixed
    /// room stands as wide as it says between the bar's gaps either side of it - C 12 and two gaps after B.
    func testRoomAtTheFootTakesTheFreeRoomOrTheWidthItSays() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar(.bottom) {
                        Button("A") {}
                        Spacer()
                        Button("B") {}
                        Spacer().width(12)
                        Button("C") {}
                    }
            } destination: { _ in Text("Pushed") }
        }
        let apart = """
            (() => {
              const at = (w) => [...document.querySelectorAll('.stateui-bottom-toolbar button')]
                .find((b) => b.innerText.trim() === w && b.getBoundingClientRect().width > 0)?.getBoundingClientRect();
              const [a, b, c] = ['A', 'B', 'C'].map(at);
              if (!a || !b || !c) return '';
              const gap = parseFloat(getComputedStyle(document.querySelector('.stateui-bottom-toolbar > .stateui-bar-actions:not([data-edge])')).columnGap);
              return (b.left - a.right > 200 ? 'far' : 'near') + ' ' + Math.round(c.left - b.right - 2 * gap);
            })()
            """
        host.settle { (try? WebBrowser.evaluate(apart, on: 0)).map { !$0.isEmpty } == true }

        XCTAssertEqual(try WebBrowser.evaluate(apart, on: 0), "far 12")
    }

    func testALoneMagnifierStaysAtTheEndOfTheFoot() throws {
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar(.bottom) {
                    SearchField(State(wrappedValue: "").projectedValue).collapses(.always)
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        let page = try XCTUnwrap(host.runtime.tree.root?.first(type: .page)?.native as? WebElement)
        let bar = try XCTUnwrap(page.footBar?.toolbar)
        func checkEnd() throws {
            host.settle { bar.search.standing == .folded }
            XCTAssertEqual(bar.search.standing, .folded)
            let gap = """
                e.getBoundingClientRect().right - parseFloat(getComputedStyle(e).paddingRight)
                  - e.querySelector('.stateui-bar-search-part > button').getBoundingClientRect().right
                """
            XCTAssertEqual(try XCTUnwrap(WebBrowser.number(gap, on: bar.node)), 0, accuracy: 0.5)
        }
        try checkEnd()
        try WebBrowser.run("e.click()", on: bar.search.button.node)
        host.settle { bar.search.standing == .opened }
        XCTAssertEqual(bar.search.standing, .opened)
        try WebBrowser.run("document.activeElement.blur()")
        try checkEnd()
    }

    /// A SEARCH MOVED BETWEEN A PAGE'S BARS STANDS ON THE ONE IT IS WRITTEN ON, there and back: one field, on one bar.
    func testASearchMovedBetweenAPagesBarsStandsOnTheOneItIsWrittenOn() throws {
        let (edge, query) = (State(wrappedValue: ToolbarEdge.top), State(wrappedValue: ""))
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Files")
                    .toolbar(edge.wrappedValue) { SearchField(query.projectedValue).placeholder("Search") }
            } destination: { _ in Text("Pushed") }
        }
        let (top, foot) = (".stateui-window > .stateui-bar", ".stateui-foot-bar")
        let holds = { (bar: String) in
            try WebBrowser.truth("!!document.querySelector('\(bar) input[type=search]')", on: 0)
        }
        host.settle { (try? holds(top)) == true }
        XCTAssertTrue(try holds(top), "written at the top")
        for (next, on, off) in [(ToolbarEdge.bottom, foot, top), (.top, top, foot), (.bottom, foot, top)] {
            edge.wrappedValue = next
            host.settle { (try? holds(on)) == true }
            XCTAssertTrue(try holds(on), "moved to \(next)")
            XCTAssertFalse(try holds(off), "and off the other bar")
        }
    }

    /// A SETTING SHOWING ONE FILE ALONE STANDS MARKED WHILE ON at a page's foot: a file keeps its own colors, so the ground is
    /// all that says it.
    func testASettingWithOneFileAtTheFootShowsItsTurn() throws {
        let on = State(wrappedValue: false)
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Editor")
                    .toolbar(.bottom) {
                        Toggle(isOn: on.projectedValue) {
                            Label("Bold", icon: "test_dot.png")
                        }
                    }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }

        let page = try XCTUnwrap(
            host.runtime.tree.root?.first(type: .page)?.native as? WebElement)
        let bar = try XCTUnwrap(page.footBar?.toolbar)
        let button = try XCTUnwrap(bar.buttons.values.first)

        host.settle {
            (try? WebBrowser.truth(
                "e.querySelector('img').naturalWidth > 0",
                on: button.node)) == true
        }
        XCTAssertEqual(try WebBrowser.evaluate("e.dataset.barItemLook", on: bar.node), "plain")
        let pressed = { (try? WebBrowser.evaluate("e.getAttribute('aria-pressed')", on: button.node)) == "true" }
        XCTAssertTrue(try WebBrowser.truth(
            "e.querySelector('img').naturalWidth > 0 && e.querySelector('span').hidden",
            on: button.node))

        try WebBrowser.run("e.style.transition = 'none'", on: button.node)
        let ground = {
            try WebBrowser.evaluate(
                "getComputedStyle(e).backgroundColor", on: button.node)
        }
        let off = try XCTUnwrap(ground())

        try WebBrowser.run("e.click()", on: button.node)
        host.settle { on.wrappedValue && pressed() }
        XCTAssertTrue(on.wrappedValue)
        XCTAssertTrue(pressed())
        XCTAssertNotEqual(try ground(), off,
                          "the file alone shows nothing of the turn")

        try WebBrowser.run("e.click()", on: button.node)
        host.settle { !on.wrappedValue }
        XCTAssertEqual(try ground(), off)
    }

    /// ANOTHER ROOM BETWEEN THE GROUPS FITS THE BAR AGAIN: with more, what has no room steps behind More; with less, it comes
    /// back.
    func testChangingTheFootsGroupSpacingFitsItsActionsAgain() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(360))])
        defer { WebBrowser.ask([("density", .number(1))]) }

        let gap = State(wrappedValue: 4.0)
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Editor")
                    .toolbar(.bottom) {
                        Button("A") {}
                        Button("B") {}
                        Button("C") {}
                        Button("D") {}
                        Button("E") {}
                        Button("F") {}
                    }
            } destination: { _ in Text("Pushed") }
            .barGroupSpacing(gap.projectedValue, at: .bottom)
        }
        defer { host.finish() }

        let page = try XCTUnwrap(
            host.runtime.tree.root?.first(type: .page)?.native as? WebElement)
        let bar = try XCTUnwrap(page.footBar?.toolbar)
        let spacing = {
            try WebBrowser.number(
                "parseFloat(getComputedStyle(e.querySelector('.stateui-bar-actions')).columnGap)",
                on: bar.node)
        }

        host.settle { (try? spacing()) == 4 && !bar.more.isShown }
        XCTAssertEqual(try spacing(), 4)
        XCTAssertFalse(WebRelay.crowded(bar.node))
        XCTAssertFalse(bar.more.isShown)

        gap.wrappedValue = 32
        host.settle { (try? spacing()) == 32 }
        XCTAssertEqual(try spacing(), 32)
        XCTAssertFalse(WebRelay.crowded(bar.node),
                       "the groups were fitted with their old spacing")
        XCTAssertTrue(bar.more.isShown,
                      "the actions beyond the window have no More")

        gap.wrappedValue = 4
        host.settle { (try? spacing()) == 4 }
        XCTAssertFalse(bar.more.isShown, "all six fit again")
    }

    /// WORDS AT THE FOOT'S END SHORTEN AS THOSE AT ITS START DO: Save stands on the bar beside a long status written with no place.
    func testTheFootShortensWordsAtItsDefaultEndToo() throws {
        WebBrowser.ask([("density", .number(1)), ("width", .number(360))])
        defer { WebBrowser.ask([("density", .number(1))]) }

        let status = String(repeating: "Synchronizing documents ", count: 8)
        let host = WebRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").toolbar(.bottom) {
                    Text(status)
                    Button("Save") {}
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }

        let page = try XCTUnwrap(
            host.runtime.tree.root?.first(type: .page)?.native as? WebElement)
        let bar = try XCTUnwrap(page.footBar?.toolbar)
        let fits = """
            (() => {
              const save = e.querySelector('button[aria-label="Save"]');
              const words = e.querySelector('.stateui-bar-label > span');
              if (!save || !words || save.closest('[hidden]') ||
                  words.closest('[hidden]')) return false;
              const s = save.getBoundingClientRect();
              const b = e.getBoundingClientRect();
              return s.right <= b.right + 0.5 &&
                     words.clientWidth > 0 &&
                     words.scrollWidth > words.clientWidth;
            })()
            """
        host.settle { (try? WebBrowser.truth(fits, on: bar.node)) == true }
        XCTAssertTrue(try WebBrowser.truth(fits, on: bar.node),
                      "the status must yield its room to Save")
        XCTAssertFalse(bar.more.isShown)
    }
}
