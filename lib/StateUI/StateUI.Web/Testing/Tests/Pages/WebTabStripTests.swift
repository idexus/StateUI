// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@testable import StateUIWeb
import XCTest

/// Whether the bars' words are white - what a theme moving would change.
@MainActor
private final class Shade {
    @State var dark = false
    @State var path: [Int] = []
}

@MainActor private let shade = Shade()

/// Two tabs under bars whose words follow the shade, written on the tabs or on the stack they stand in.
private struct ShadedTabs: View {
    let onTheStack: Bool

    var body: some View {
        let words: Color = shade.dark ? .white : .black
        let tabs = TabView([0, 1]) { Text("\($0)").pageTitle("Tab \($0)") }
        if onTheStack {
            NavigationStack(shade.$path) { tabs } destination: { Text("\($0)") }.barForegroundColor(words)
        } else {
            tabs.barForegroundColor(words)
        }
    }
}

/// A tabbed view's strip in a running host, which a browser's page runs (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebTabStripTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    /// The strip's words follow the bars' on its path as they change - a theme moving them, a state - written on the
    /// tabs or on the stack they stand in.
    func testTheStripFollowsTheBarsWordsAsTheyChange() throws {
        for onTheStack in [false, true] {
            shade.dark = false
            let host = WebRuntime.running { ShadedTabs(onTheStack: onTheStack) }
            defer { host.finish() }
            host.step()
            let tabs = try XCTUnwrap(host.views(WebTabView.self).first)
            let words = {
                (try? WebBrowser.evaluate("e.style.getPropertyValue('--stateui-bar-foreground')", on: tabs.strip.node))
                    ?? nil
            }
            XCTAssertEqual(words(), "rgb(0 0 0 / 1)", onTheStack ? "on the stack" : "on the tabs")

            shade.dark = true
            host.settle { words() == "rgb(255 255 255 / 1)" }

            XCTAssertEqual(words(), "rgb(255 255 255 / 1)", onTheStack ? "on the stack" : "on the tabs")
        }
    }

    /// A PRESS BEGUN ON A TAB SELECTS NONE THAT TAKES ITS PLACE before it lifts.
    func testAPressDoesNotSelectAReplacementTab() throws {
        let choices = State(wrappedValue: ["A", "B"])
        let selected = State(wrappedValue: "B")
        let host = WebRuntime.running(reducesMotion: true) {
            TabView(choices.wrappedValue) { tab in
                Text(tab).pageTitle(tab)
            }
            .selection(selected.projectedValue)
        }
        defer { host.finish() }

        let tabs = try XCTUnwrap(host.views(WebTabView.self).first)
        let first = "e.querySelector('[role=tab]')"
        let x = try XCTUnwrap(WebBrowser.number(
            "\(first).getBoundingClientRect().left + 10", on: tabs.strip.node))
        let y = try XCTUnwrap(WebBrowser.number(
            "\(first).getBoundingClientRect().top + 10", on: tabs.strip.node))
        func mouse(_ event: String) {
            WebBrowser.ask([
                ("mouse", .words(event)), ("x", .number(x)), ("y", .number(y))
            ])
        }

        mouse("mousePressed")
        choices.wrappedValue = ["C", "B"]
        let caption = "\(first).textContent.trim()"
        host.settle {
            (try? WebBrowser.evaluate(caption, on: tabs.strip.node)) == "C"
        }
        XCTAssertEqual(try WebBrowser.evaluate(caption, on: tabs.strip.node), "C")
        mouse("mouseReleased")
        for _ in 0..<3 { host.step() }
        XCTAssertEqual(selected.wrappedValue, "B",
                       "a press on tab A selected its replacement C")
    }

    /// A TAB KEEPS ITS OWN BUTTON as another comes before it: the keyboard stays on it, and a click on it selects it.
    func testATabKeepsItsButtonAsAnotherComesBeforeIt() throws {
        let choices = State(wrappedValue: ["A", "B"])
        let selected = State(wrappedValue: "B")
        let host = WebRuntime.running(reducesMotion: true) {
            TabView(choices.wrappedValue) { tab in
                Text(tab).pageTitle(tab)
            }
            .selection(selected.projectedValue)
        }
        defer { host.finish() }
        let tabs = try XCTUnwrap(host.views(WebTabView.self).first)
        func words() -> String? {
            (try? WebBrowser.evaluate("[...e.children].map(t => t.textContent.trim()).join(' ')", on: tabs.strip.node)) ?? nil
        }
        try WebBrowser.run("e.children[0].focus()", on: tabs.strip.node)

        choices.wrappedValue = ["C", "A", "B"]
        host.settle { words() == "C A B" }
        XCTAssertEqual(words(), "C A B")
        XCTAssertTrue(try WebBrowser.truth("document.activeElement === e.children[1]", on: tabs.strip.node),
                      "the keyboard left the tab it was on")
        try WebBrowser.run("e.children[1].click()", on: tabs.strip.node)
        host.settle { selected.wrappedValue == "A" }
        XCTAssertEqual(selected.wrappedValue, "A")
    }

    /// A TAB THAT STAYS IS NOT MOVED as the one before it goes: a press on it goes on.
    func testATabThatStaysIsNotTakenOutAsAnotherGoes() throws {
        let choices = State(wrappedValue: ["A", "B"])
        let selected = State(wrappedValue: "B")
        let host = WebRuntime.running(reducesMotion: true) {
            TabView(choices.wrappedValue) { tab in Text(tab).pageTitle(tab) }.selection(selected.projectedValue)
        }
        defer { host.finish() }
        let strip = try XCTUnwrap(host.views(WebTabView.self).first).strip
        try WebBrowser.run("""
            const b = e.children[1];
            window.tabMoves = 0;
            new MutationObserver((all) => all.forEach((each) => {
              if ([...each.removedNodes].includes(b)) window.tabMoves++;
            })).observe(e, { childList: true });
            """, on: strip.node)
        defer { try? WebBrowser.run("delete window.tabMoves") }

        choices.wrappedValue = ["C", "B"]
        let words = "[...e.children].map(t => t.textContent.trim()).join(' ')"
        host.settle { (try? WebBrowser.evaluate(words, on: strip.node)) == "C B" }
        XCTAssertEqual(try WebBrowser.evaluate(words, on: strip.node), "C B")
        XCTAssertEqual(try WebBrowser.number("window.tabMoves", on: 0), 0, "the tab that stayed was taken out")
    }

    /// A TAB IS KNOWN BY ITS VALUE, whatever identity its page's own arrangement has.
    func testAnAnchoredTabsInnerNameIsNoOtherTabsKey() throws {
        let selected = State(wrappedValue: "home")
        let path = State(wrappedValue: [Int]())

        @ViewBuilder func work(_ recent: Bool) -> some View {
            if recent {
                NavigationStack(path.projectedValue) {
                    Text("Recent")
                } destination: { _ in Text("Log") }
            } else {
                NavigationStack(path.projectedValue) {
                    Text("Work")
                } destination: { _ in Text("Note") }
            }
        }

        let host = WebRuntime.running(reducesMotion: true) {
            TabView(["home", "work"]) { tab in
                if tab == "home" {
                    Text("First").pageTitle("Home")
                } else {
                    work(false).id("home").onCreated {}.pageTitle("Work")
                }
            }
            .selection(selected.projectedValue)
        }
        defer { host.finish() }

        let strip = try XCTUnwrap(host.views(WebTabView.self).first).strip
        XCTAssertEqual(try WebBrowser.number("e.children.length", on: strip.node), 2)
        try WebBrowser.run("e.children[1].click()", on: strip.node)
        host.settle { selected.wrappedValue == "work" }
        XCTAssertEqual(selected.wrappedValue, "work",
                       "the inner name selected the other tab")
    }
}
