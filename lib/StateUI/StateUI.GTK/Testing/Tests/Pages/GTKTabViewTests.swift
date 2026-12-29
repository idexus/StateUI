// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import StateUIConformance
import XCTest

@MainActor
final class GTKTabViewTests: XCTestCase {
    /// A tabbed view shown by the window stands in a frame whose switcher stands in a bar of its own beneath the
    /// header bar, which carries the selected tab's title; what the user selects reaches the selection, the pages
    /// hear it, and the header bar carries the selected tab's actions.
    func testTheSwitcherSelectsATabBeneathTheHeaderBar() throws {
        try onUIThread {
            let tab = State(wrappedValue: "one")
            let log = Received<String>()
            let host = GTKRuntime.running {
                TabView(["one", "two"]) { name in
                    TitledPage(
                        title: name == "one" ? "One" : "Two", log: log,
                        actions: name == "two" ? [ToolbarButton("Share")] : [])
                }
                .selection(tab.projectedValue)
            }
            let tabs = try XCTUnwrap(host.views(GTKTabView.self).first)
            let bars = try XCTUnwrap(host.window?.pageBars)
            XCTAssertTrue(bars.chrome.tabRows.first === tabs.switcher)
            XCTAssertEqual(bars.chrome.title, "One", "nothing beneath: the selected tab names the frame")
            XCTAssertEqual(gtk_widget_is_ancestor(tabs.switcher.widget, bars.header), 0, "not in the header bar")
            XCTAssertNotEqual(gtk_widget_is_ancestor(tabs.switcher.widget, bars.widget), 0, "but in the frame's bars")

            log.values = []
            tabs.selectByUser(1)
            host.runtime.pump.turn()
            XCTAssertEqual(tab.wrappedValue, "two")
            XCTAssertEqual(log.values, ["One disappearing", "Two appearing"])
            XCTAssertEqual(bars.buttons.map(\.text), ["Share"])
        }
    }

    func testATabsPictureAndWordsHaveRoomInsideTheSelectedPill() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                TabView(["Example", "In Code"]) { title in
                    Text(title).pageTitle(title).pageIcon(.home)
                }
            }
            defer { host.finish() }
            let tabs = try XCTUnwrap(host.views(GTKTabView.self).first)
            for index in 0...1 {
                tabs.selectByUser(index)
                host.layOut()
                let tab = adw_toggle_group_get_toggle(tabs.switcher.widget.opaque, guint(index))
                let face = try XCTUnwrap(adw_toggle_get_child(tab))
                let start = gtk_widget_get_margin_start(face)
                XCTAssertGreaterThanOrEqual(start, 8)
                XCTAssertEqual(gtk_widget_get_margin_end(face), start)
            }
        }
    }

    /// A tab asked for past every whole number a host holds - a number past `Int` - names none: the first shows.
    func testATabPastEveryWholeNumberNamesNone() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                TabView(["one", "two"]) { name in TitledPage(title: name == "one" ? "One" : "Two") }
                    .setValue(TabViewContract.selectedTab, Int.max)
            }
            let tabs = try XCTUnwrap(host.views(GTKTabView.self).first)
            XCTAssertEqual(tabs.shownIndex, 0)
        }
    }

    /// A tabbed view pushed on a stack is a page of it, in a frame holding its switcher beneath the header bar, which
    /// - and the window - keeps the title of the page beneath.
    func testATabViewPushedOnAStackStandsInAFrame() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    TitledPage(title: "Home")
                } destination: { _ in
                    TabView(["a", "b"]) { name in TitledPage(title: name) }
                }
            }
            let tabs = try XCTUnwrap(host.views(GTKTabView.self).first)
            let navigation = try XCTUnwrap(host.views(GTKNavigationStackView.self).first)
            XCTAssertTrue(navigation.pageBars.last?.chrome.tabRows.first === tabs.switcher)
            XCTAssertEqual(navigation.pageBars.last?.chrome.title, "Home")
            XCTAssertEqual(host.windowTitle, "Home")
        }
    }

    /// A TAB OUT OF SIGHT TURNS NO EDGE OF THE BAR: its rows, moved by their state while another tab shows, leave the
    /// other's bar flat.
    func testATabOutOfSightTurnsNoEdgeOfTheBar() throws {
        try onUIThread {
            let (tab, offset) = (State(wrappedValue: 0), State(wrappedValue: Point(x: 0, y: 0)))
            let host = GTKRuntime.running(reducesMotion: true) {
                TabView([0, 1]) { number in
                    if number == 0 {
                        ScrollView { Rectangle().fill(.red).height(3000) }.scrollOffset(offset.projectedValue)
                    } else {
                        Text("Second")
                    }
                }
                .selection(tab.projectedValue)
                .scrollEdge(.hard, at: .top)
            }
            let bars = try XCTUnwrap(host.window?.pageBars)
            let style = { adw_toolbar_view_get_top_bar_style(bars.widget.opaque) }
            offset.wrappedValue = Point(x: 0, y: 100)
            host.settle { style() == ADW_TOOLBAR_RAISED_BORDER }
            XCTAssertEqual(style(), ADW_TOOLBAR_RAISED_BORDER, "its rows past the bar")
            offset.wrappedValue = Point(x: 0, y: 0)
            host.settle { style() == ADW_TOOLBAR_FLAT }

            tab.wrappedValue = 1
            host.settle { host.views(GTKTabView.self).first?.shownIndex == 1 }
            offset.wrappedValue = Point(x: 0, y: 100)
            for _ in 0..<3 { host.step() }
            XCTAssertEqual(style(), ADW_TOOLBAR_FLAT, "the second tab's bar")
        }
    }

    /// A page hiding its header hides neither the tabs, which are the only way to the others, nor the actions at its foot.
    func testHidingTheHeaderKeepsTheSheetsTabsAndFoot() throws {
        try onUIThread {
            let driver = GTKDriver()
            let tree = driver.start(clock: nil, reducesMotion: true) {
                Text("Under").sheet(
                    isPresented: State(wrappedValue: true).projectedValue
                ) {
                    TabView([0, 1]) { number in
                        Text("Page \(number)")
                            .pageTitle("Tab \(number)")
                            .showsNavigationBar(false)
                            .toolbar(.bottom) { Button("Keep") {} }
                    }
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let tabs = try XCTUnwrap(host.views(GTKTabView.self).first)
            let page = try XCTUnwrap(tree.root?.first(type: .tabView)?.visiblePage)
            let frame = try driver.bars(of: page)
            host.settle { gtk_widget_get_mapped(tabs.switcher.widget) != 0 }

            XCTAssertNotEqual(gtk_widget_get_mapped(tabs.switcher.widget), 0,
                              "hiding the header took the tabs away")
            XCTAssertEqual(frame.bottomToolbar?.buttons.map(\.text), ["Keep"],
                           "hiding the header took the foot away")
        }
    }

    /// Tabs in a tab stand in the window as two switchers, the outer one's first.
    func testBothSwitchersOfTabsInATabStandInTheWindow() throws {
        try onUIThread {
            let driver = GTKDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                TabView([0, 1]) { outer in
                    if outer == 0 {
                        TabView([0, 1]) { inner in
                            Text("Inner \(inner)").pageTitle("Inner \(inner)")
                        }
                        .pageTitle("Library")
                    } else {
                        Text("Other").pageTitle("Other")
                    }
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let tabs = host.views(GTKTabView.self)
            XCTAssertEqual(tabs.count, 2)
            host.settle {
                tabs.allSatisfy { gtk_widget_get_mapped($0.switcher.widget) != 0 }
            }
            for each in tabs {
                XCTAssertNotNil(gtk_widget_get_root(each.switcher.widget),
                                "a tab switcher was never put in the window")
                XCTAssertNotEqual(gtk_widget_get_mapped(each.switcher.widget), 0)
            }
        }
    }
}
