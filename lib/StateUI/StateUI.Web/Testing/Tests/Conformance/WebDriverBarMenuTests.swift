// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIConformance
@testable import StateUIWeb
import XCTest

/// The driver reads and chooses a bar's button's menu where the button stands: behind the More of its own page's bar
/// at the foot, while both pages of a sidebar view show theirs, and behind the shown page's where a stack's pages share
/// it. A host runs in the page, so the suite runs it in a browser (the stateui tool's `WebSuite.inBrowser`).
@MainActor
final class WebDriverBarMenuTests: XCTestCase {
    override func setUp() async throws {
        WebTestLoop.started
    }

    func testReadingOverflowWaitsForTheRowMovingAcrossMore() throws {
        let holds = State(wrappedValue: false)
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: false) {
            VStack {
                Text("Above")
                Toolbar {
                    if holds.wrappedValue {
                        Button("Bold") {}.id("bold")
                        Button("Clear") {}.id("clear").placement(at: .overflow)
                    }
                }.id("toolbar")
                Text("Below").id("below")
            }.spacing(12)
        }
        defer { driver.close() }
        let toolbar = try XCTUnwrap(tree.root?.first(id: .named("toolbar")))
        let below = try XCTUnwrap(tree.root?.first(id: .named("below")))
        let row = try XCTUnwrap((below.native as? WebElement)?.view)
        let start = try XCTUnwrap(WebBrowser.number("stateui.box(e)[1]", on: row.node))
        WebRelay.entry {
            holds.wrappedValue = true
            driver.turn()
        }
        let layouts = try XCTUnwrap(driver.runtime?.runtime.travelingLayouts)
        try WebBrowser.run("""
            window.rowTop = -1;
            window.readTop = () => { window.rowTop = stateui.box(e)[1]; };
            window.addEventListener('pointerdown', window.readTop, true);
            """, on: row.node)
        defer {
            try? WebBrowser.run("window.removeEventListener('pointerdown', window.readTop, true); delete window.readTop; delete window.rowTop")
        }
        XCTAssertEqual(try driver.toolbar(toolbar), "|[bold]|clear")
        let top = try WebBrowser.number("window.rowTop", on: row.node)
        for _ in 0..<150 {
            guard layouts.travel(of: below.mount) != nil else { break }
            driver.step()
        }
        let end = try XCTUnwrap(WebBrowser.number("stateui.box(e)[1]", on: row.node))
        XCTAssertGreaterThan(end, start)
        XCTAssertEqual(top, end)
    }

    func testAButtonBehindItsPagesFootIsReadThere() throws {
        let heard = Received<String>()
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            SidebarView {
                Text("Places").toolbar(.bottom) {
                    Button("Sort") {}.placement(at: .overflow).id("sort")
                        .menu { Button("By name") { heard.values.append("name") }.id("byName") }
                }
            } detail: {
                Text("Notes").toolbar(.bottom) {
                    Button("Share") {}.placement(at: .overflow).id("share")
                        .menu { Button("Mail") { heard.values.append("mail") }.id("mail") }
                }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { driver.runtime?.finish() }
        for _ in 0..<5 { driver.step() }
        let element = { (id: String) in try XCTUnwrap(tree.root?.first(id: .named(id)), id) }
        let shown = "!e.hidden && !e.closest('[hidden]')"
        let mores = driver.footToolbars(in: tree.root).map(\.more.node)
        XCTAssertEqual(try mores.filter { try WebBrowser.truth(shown, on: $0) }.count, 2, "both pages show their More")

        XCTAssertEqual(try driver.buttonMenu(of: element("share")), "Share;-;Mail", "the detail's own")
        XCTAssertEqual(try driver.buttonMenu(of: element("sort")), "Sort;-;By name", "the sidebar's own")
        try driver.perform(.activate, on: element("mail"))
        for _ in 0..<5 {
            guard heard.values.isEmpty else { break }
            driver.step()
        }
        XCTAssertEqual(heard.values, ["mail"], "chosen in the detail's")
    }

    func testAButtonAStacksPagesShareIsReadOnThePageShown() throws {
        let heard = Received<String>()
        let path = State(wrappedValue: [Int]())
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            NavigationStack(path.projectedValue) {
                Text("Root").pageTitle("Root")
            } destination: { _ in
                Text("Detail").pageTitle("Detail")
            }
            .toolbar(.bottom) {
                Button("Shared") {}.placement(at: .overflow).id("shared")
                    .menu { Button("Shared action") { heard.values.append("shared") }.id("action") }
            }
        }
        defer { driver.runtime?.finish() }
        let element = { (id: String) in try XCTUnwrap(tree.root?.first(id: .named(id)), id) }
        for (pushed, feet) in [([1], 2), ([], 1)] {
            path.wrappedValue = pushed
            for _ in 0..<8 { driver.step() }
            let shared = try element("shared")
            let holding = driver.footToolbars(in: tree.root).filter { $0.standsBehindForTesting(shared) }
            XCTAssertEqual(holding.count, feet, "the pages whose feet hold it, \(pushed)")

            XCTAssertEqual(try driver.buttonMenu(of: element("shared")), "Shared;-;Shared action", "\(pushed)")
            let before = heard.values.count
            try driver.perform(.activate, on: element("action"))
            for _ in 0..<5 {
                guard heard.values.count == before else { break }
                driver.step()
            }
            XCTAssertEqual(heard.values.count, before + 1, "chosen on the page shown, \(pushed)")
        }
    }

    /// A window's menus are read as its bar offers them: behind its More while its page shows menus, and none while
    /// it shows none - the bar hiding its More, which no user can click.
    func testAWindowsMenusAreReadAsItsBarOffersThem() throws {
        let shows = State(wrappedValue: true)
        let driver = WebDriver()
        let tree = driver.start(clock: nil, reducesMotion: true) {
            if shows.wrappedValue {
                Text("Notes").menuBar { Menu("File") { Button("New") {} } }
            } else {
                Text("Notes")
            }
        }
        defer { driver.runtime?.finish() }
        for _ in 0..<5 { driver.step() }
        let window = try XCTUnwrap(tree.root?.first(type: .window))
        XCTAssertEqual(try driver.menu(of: window), "File[New]", "behind its More")

        shows.wrappedValue = false
        for _ in 0..<5 { driver.step() }
        XCTAssertEqual(try driver.menu(of: window), "", "no More shown, no menu")

        shows.wrappedValue = true
        for _ in 0..<5 { driver.step() }
        XCTAssertEqual(try driver.menu(of: window), "File[New]", "the menu brings the bar back")
    }
}
