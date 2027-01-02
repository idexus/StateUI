// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) @testable import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIWeb
import XCTest

/// The page on a touch screen: its pointer a finger, which hovers nowhere. The browser draws, so the suite runs it in a
/// browser (the stateui tool's `WebSuite.inBrowser`), on a tab of its own - a touch screen stands for the rest of its
/// run.
@MainActor
final class WebTouchScreenTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// A TAPPED CONTROL SHOWS ITS OWN PRESS: the browser's tap highlight - the gray box a phone's browser flashes over
    /// what a finger lifts from, darker than the press it ends - lies over no button and no view hearing a tap, each
    /// of which shows its press itself; a link's words alone keep it, having no press of their own.
    func testATappedControlShowsItsOwnPressNotTheBrowsersHighlight() throws {
        WebBrowser.ask([("touchScreen", .truth(true))])
        let host = WebRuntime.running {
            VStack {
                Button("Save") {}
                Text("Card").onTapped {}
                Link("Swift", address: "https://www.swift.org")
            }
        }
        host.settle { (try? WebBrowser.truth("!!document.querySelector('[data-taps]')", on: 0)) == true }
        let highlight = { (what: String) throws -> String in
            try XCTUnwrap(WebBrowser.evaluate(
                "getComputedStyle(\(what)).getPropertyValue('-webkit-tap-highlight-color')", on: 0))
        }
        let save = "[...document.querySelectorAll('button')].find((b) => b.innerText.trim() === 'Save')"
        XCTAssertEqual(try highlight(save), "rgba(0, 0, 0, 0)", "a button shows its own press")
        XCTAssertEqual(try highlight("document.querySelector('[data-taps]')"), "rgba(0, 0, 0, 0)",
                       "a view hearing a tap shows its own")
        XCTAssertNotEqual(try highlight("document.querySelector('.stateui-link')"), "rgba(0, 0, 0, 0)",
                          "a link's words keep the browser's")
    }

    /// A CONTROL IS AS TALL AS A FINGER NEEDS, 44 points, where its look gives its height, and as tall as the
    /// application says where it says so; what has no box of its own - a link's words - grows none.
    func testAControlIsAsTallAsAFingerNeeds() throws {
        WebBrowser.ask([("touchScreen", .truth(true))])
        let host = WebRuntime.running {
            VStack {
                Button("Save") {}.id("button")
                Button("Short") {}.height(30).id("stated")
                Button("More") {}.menu { Button("Duplicate") {} }.id("menu")
                Picker(["S", "L"], selection: State(wrappedValue: "S").projectedValue).kind(.segmented).id("segments")
                Slider(State(wrappedValue: 0.5).projectedValue).id("slider")
                Toggle("Sound", isOn: State(wrappedValue: true).projectedValue).id("toggle")
                TextField(State(wrappedValue: "Ada").projectedValue).id("field")
                Link("Swift", address: "https://www.swift.org").id("link")
                // In a row, whose height is its tallest view's: each stands in one of its own.
                HStack { Button("Save") {}.id("row button") }
                HStack { Button("Save") {}.padding(4).id("row padded") }
                HStack { Button {} label: { Label("Back", icon: .back) }.shows(.iconOnly).id("row icon") }
                HStack { Slider(State(wrappedValue: 0.5).projectedValue).id("row slider") }
                HStack { Toggle("Sound", isOn: State(wrappedValue: true).projectedValue).id("row toggle") }
                HStack { Toggle("", isOn: State(wrappedValue: true).projectedValue).id("row bare toggle") }
                HStack { TextField(State(wrappedValue: "Ada").projectedValue).id("row field") }
                HStack { Button("Low") {}.id("low row") }.height(30)
            }
        }
        host.settle { (try? WebBrowser.truth("!!document.querySelector('input[type=range]')", on: 0)) == true }
        func height(_ id: String) throws -> Double {
            let view = try XCTUnwrap((host.runtime.tree.root?.first(id: .named(id))?.native as? WebElement)?.view)
            return try XCTUnwrap(WebBrowser.number("e.getBoundingClientRect().height", on: view.node))
        }
        for id in ["button", "menu", "segments", "slider", "toggle", "field", "row button", "row padded", "row icon",
                   "row slider", "row toggle", "row bare toggle", "row field"] {
            XCTAssertGreaterThanOrEqual(try height(id), 44, id)
            XCTAssertLessThanOrEqual(try height(id), 48, "\(id): no taller than it needs")
        }
        XCTAssertEqual(try height("low row"), 30, "a row lower than a finger gives its height")
        XCTAssertEqual(try height("stated"), 30, "the application's own height stands")
        XCTAssertLessThan(try height("link"), 44, "a link's words have no box to grow")

        // A menu's entry, as the page shows one: its look is the menu's, wherever the menu hangs.
        try WebBrowser.run("""
            (() => { const menu = document.createElement('div'); menu.className = 'stateui-menu'; menu.id = 'probe';
              menu.style.display = 'grid'; menu.append(document.createElement('button')); document.body.append(menu); })()
            """)
        let entry = try XCTUnwrap(WebBrowser.number("document.querySelector('#probe > button').getBoundingClientRect().height", on: 0))
        try WebBrowser.run("document.getElementById('probe').remove()")
        XCTAssertGreaterThanOrEqual(entry, 44, "a menu's entry")
    }

    /// A FINGER'S TAPS RUN ON THE VIEW THOUGH THE BROWSER COUNTS EACH ALONE: a phone's browser clicks every tap with a
    /// count of one, so the view counts a finger's run itself - two quick taps where it stands are a double tap, as a
    /// touch's taps are on every host.
    func testAFingersTwoQuickTapsAreADoubleTap() throws {
        let doubled = DoubleTaps()
        let host = WebRuntime.running {
            Text("Reset").onTapped(count: 2) { doubled.values.append(2) }
        }
        let reset = "[...document.querySelectorAll('[data-taps]')].find((e) => e.innerText.trim() === 'Reset')"
        host.settle { (try? WebBrowser.truth("!!\(reset)", on: 0)) == true }
        // A finger's tap as a phone's browser tells it: its press and release, then a click counting one.
        // Both in one call, a few milliseconds apart, as a quick double tap stands.
        let taps = """
            ((e) => { for (const _ of [1, 2]) { const r = e.getBoundingClientRect(), x = r.left + r.width / 2, y = r.top + r.height / 2;
              const at = { bubbles: true, cancelable: true, composed: true, clientX: x, clientY: y, pointerId: 7,
                pointerType: 'touch', isPrimary: true, button: 0 };
              e.dispatchEvent(new PointerEvent('pointerdown', { ...at, buttons: 1 }));
              e.dispatchEvent(new PointerEvent('pointerup', { ...at, buttons: 0 }));
              e.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, clientX: x, clientY: y, detail: 1 }));
            } })(\(reset))
            """
        try WebBrowser.run(taps)
        host.settle { !doubled.values.isEmpty }
        XCTAssertEqual(doubled.values, [2], "two quick taps of a finger")
    }

    /// On a touch screen a button the user tapped is not left lit: what lights a button under the pointer waits for a
    /// pointer that hovers, which a finger is not - the browser holds the tapped one hovered till the next tap.
    func testATappedButtonIsNotLeftLitOnATouchScreen() throws {
        WebBrowser.ask([("touchScreen", .truth(true))])
        XCTAssertFalse(try WebBrowser.truth("matchMedia('(any-hover: hover)').matches", on: 0), "a finger hovers nowhere")
        let host = WebRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Notes").toolbar { Button("Save") }
            } destination: { _ in Text("Pushed") }
        }
        let save = "[...document.querySelectorAll('.stateui-window > .stateui-bar button')]"
            + ".find((b) => b.innerText.trim() === 'Save')"
        host.settle { (try? WebBrowser.truth("!!\(save)", on: 0)) == true }
        // The button's fade is taken out, so its color reads at once.
        try WebBrowser.run("\(save).style.transition = 'none'")
        let ground = try XCTUnwrap(WebBrowser.evaluate("getComputedStyle(\(save)).backgroundColor", on: 0))
        let middle = try XCTUnwrap(WebBrowser.evaluate(
            "(() => { const r = \(save).getBoundingClientRect(); return (r.left + r.width / 2) + ',' + (r.top + r.height / 2); })()",
            on: 0)).split(separator: ",").compactMap { Double($0) }

        WebBrowser.ask([("touch", .words("touchStart")), ("points", .points([Point(x: middle[0], y: middle[1])]))])
        WebBrowser.ask([("touch", .words("touchEnd")), ("points", .points([]))])
        let lit = { try WebBrowser.evaluate("getComputedStyle(\(save)).backgroundColor", on: 0) }
        // The press's own light goes as the finger lifts; what stays is the browser's hover.
        host.settle { (try? WebBrowser.truth("\(save).matches(':active')", on: 0)) == false }

        XCTAssertTrue(try WebBrowser.truth("\(save).matches(':hover')", on: 0), "the browser holds the tapped button hovered")
        XCTAssertEqual(try lit(), ground, "and leaves it unlit")
    }
}

/// The double taps a view heard.
@MainActor
private final class DoubleTaps {
    var values: [Int] = []
}
