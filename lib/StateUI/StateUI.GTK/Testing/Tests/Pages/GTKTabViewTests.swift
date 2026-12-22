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
            XCTAssertTrue(bars.chrome.tabs === tabs.switcher)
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
            XCTAssertTrue(navigation.pageBars.last?.chrome.tabs === tabs.switcher)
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
}
