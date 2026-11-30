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
final class GTKSidebarViewTests: XCTestCase {
    /// Each pane is a page in a frame of its own; a window wide enough for both opens with the sidebar shown, and
    /// the binding hears it.
    func testAWideWindowOpensWithItsSidebarBesideTheDetail() throws {
        try onUIThread {
            let open = State(wrappedValue: false)
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TitledPage(title: "Detail")
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            XCTAssertEqual(split.sidebarBars?.chrome.title, "Menu")
            XCTAssertEqual(split.detailBars?.chrome.title, "Detail")
            XCTAssertEqual(host.windowTitle, "Detail")

            host.settle { open.wrappedValue }
            XCTAssertTrue(split.isPresented, "shown beside the detail")
            XCTAssertTrue(open.wrappedValue, "and the binding heard it")
            XCTAssertFalse(split.isCollapsed)
        }
    }

    /// A sidebar view the window shows in another's place is let go of with its collapsing: the breakpoint stands with
    /// the split, not with the window, which would gather one for every split it ever showed.
    func testASidebarViewShownInAnothersPlaceIsLetGoOf() throws {
        try onUIThread {
            let first = State(wrappedValue: true)
            let host = GTKRuntime.running {
                if first.wrappedValue {
                    SidebarView {
                        TitledPage(title: "Menu")
                    } detail: { TitledPage(title: "First") }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                } else {
                    SidebarView {
                        TitledPage(title: "Menu")
                    } detail: { TitledPage(title: "Second") }
                    .showsSidebar(State(wrappedValue: true).projectedValue)
                }
            }
            host.layOut()
            let watched = UnsafeMutablePointer<gpointer?>.allocate(capacity: 1)
            defer { watched.deallocate() }
            let breakpoint = try XCTUnwrap(host.views(GTKSidebarView.self).first?.breakpointForTesting)
            watched.pointee = UnsafeMutableRawPointer(breakpoint)
            g_object_add_weak_pointer(UnsafeMutablePointer<GObject>(breakpoint), watched)

            first.wrappedValue = false
            host.settle { host.windowTitle == "Second" && watched.pointee == nil }
            XCTAssertNil(watched.pointee, "the first split's breakpoint outlived it")
            if let left = watched.pointee { g_object_remove_weak_pointer(left.assumingMemoryBound(to: GObject.self), watched) }
        }
    }

    /// The chrome's own buttons say the library's words in the system's language (`ChromeWords`): the sidebar's
    /// toggle, and the main menu holding a page's menus.
    func testTheChromesButtonsSayTheLibrarysWords() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TitledPage(title: "Detail").menuBar { Menu("File") { MenuItem("Open") } }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            host.layOut()
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let words = CoreLink().chromeWords
            let toggle = try XCTUnwrap(split.detailBars?.sidebarToggle)
            XCTAssertEqual(gtk_widget_get_tooltip_text(toggle.widget).map { String(cString: $0) }, words.sidebar)
            let menu = try XCTUnwrap(split.detailBars?.mainMenu?.button)
            XCTAssertEqual(gtk_widget_get_tooltip_text(menu).map { String(cString: $0) }, words.mainMenu)
        }
    }

    /// A sidebar whose page says no title names its pane's bar by the application's name; the detail stays untitled.
    func testAnUntitledSidebarIsNamedByTheApplication() throws {
        try onUIThread {
            // A test process names no application; one does, as GLib gives it.
            if g_get_application_name() == nil { g_set_application_name("Notes") }
            let host = GTKRuntime.running {
                SidebarView { Text("Sidebar") } detail: { Text("Detail") }.showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let name = host.runtime.core.applicationName

            XCTAssertFalse(name.isEmpty, "the host reported the application's name")
            XCTAssertEqual(split.sidebarBars?.chrome.title, name)
            XCTAssertEqual(split.detailBars?.chrome.title, "")
        }
    }

    /// A sidebar beside the detail lets the window through its pane, shaded a breath where the sidebar view says no
    /// material; under a material of its own the pane is clear.
    func testASidebarBesideTheDetailLetsTheWindowThrough() throws {
        try onUIThread {
            let material = State(wrappedValue: Material(light: nil, dark: nil))
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TitledPage(title: "Detail")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
                .sidebarBackground(material.projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            XCTAssertFalse(split.isCollapsed)
            XCTAssertNotEqual(gtk_widget_has_css_class(split.splitWidgetForTesting, "stateui-sidebar-shaded"), 0)

            material.wrappedValue = .color(Color(hex: 0x512BD4))
            host.settle { gtk_widget_has_css_class(split.splitWidgetForTesting, "stateui-sidebar-clear") != 0 }
            XCTAssertNotEqual(gtk_widget_has_css_class(split.splitWidgetForTesting, "stateui-sidebar-clear"), 0)
        }
    }

    /// A sidebar view's bar colors paint both panes' header bars, the sidebar's as the detail's.
    func testBothPanesHeaderBarsWearTheSidebarViewsColors() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TitledPage(title: "Detail")
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
                .barBackground(Color(hex: 0xFF0000))
                .barForegroundColor(Color(hex: 0xFFFFFF))
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let sidebar = try XCTUnwrap(split.sidebarBars)
            let detail = try XCTUnwrap(split.detailBars)
            host.layOut()

            XCTAssertEqual(GTKTestHost.pixels(of: sidebar.header, at: [(4, 4)]), [0xFFFF_0000], "the sidebar's")
            XCTAssertEqual(GTKTestHost.pixels(of: detail.header, at: [(4, 4)]), [0xFFFF_0000], "the detail's")
        }
    }

    /// A sidebar the user closed takes no focus: Tab from the detail's field goes round the window and never reaches
    /// what the sidebar holds - until the sidebar shows again.
    func testAClosedSidebarTakesNoFocus() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = GTKRuntime.running {
                SidebarView {
                    VStack { Button("Sign out") }
                } detail: {
                    VStack { TextField(State(wrappedValue: "").projectedValue) }
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let leave = try XCTUnwrap(host.views(GTKButtonView.self).first { $0.text == "Sign out" })
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            host.settle { split.isPresented }
            try XCTUnwrap(split.detailBars?.sidebarToggle ?? nil).click()
            host.settle { !split.isPresented }
            XCTAssertFalse(open.wrappedValue)
            host.layOut()

            let window = try XCTUnwrap(host.window).widget
            let reaches = { () -> Bool in
                _ = gtk_widget_grab_focus(field.widget)
                for _ in 0..<12 {
                    _ = gtk_widget_child_focus(window, GTK_DIR_TAB_FORWARD)
                    if gtk_widget_has_focus(leave.widget) != 0 { return true }
                }
                return false
            }
            XCTAssertFalse(reaches(), "the closed sidebar's button")

            try XCTUnwrap(split.detailBars?.sidebarToggle ?? nil).click()
            host.settle { split.isPresented }
            XCTAssertTrue(reaches(), "open again, it takes the focus")
        }
    }

    /// The detail's header bar carries the sidebar's toggle, pressed in while it shows; the user hides the sidebar
    /// with it and the binding hears the user, then shows it again.
    func testTheDetailsToggleHidesAndShowsTheSidebar() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TitledPage(title: "Detail")
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let toggle = try XCTUnwrap(split.detailBars?.sidebarToggle)
            XCTAssertEqual(gtk_toggle_button_get_active(toggle.widget.of(GtkToggleButton.self)), 1)

            toggle.click()
            XCTAssertFalse(split.isPresented)
            XCTAssertFalse(open.wrappedValue)
            XCTAssertEqual(gtk_toggle_button_get_active(toggle.widget.of(GtkToggleButton.self)), 0)

            toggle.click()
            XCTAssertTrue(split.isPresented)
            XCTAssertTrue(open.wrappedValue)
        }
    }

    /// A stack in the detail carries its own pages' header bars, the sidebar's toggle on the top page's.
    func testAStackInTheDetailCarriesTheToggleOnItsTopPage() throws {
        try onUIThread {
            let path = State(wrappedValue: [Int]())
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    NavigationStack(path.projectedValue) {
                        TitledPage(title: "Home")
                    } destination: { number in
                        TitledPage(title: "Page \(number)")
                    }
                }
                .showsSidebar(State(wrappedValue: true).projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let navigation = try XCTUnwrap(host.views(GTKNavigationStackView.self).first)
            XCTAssertNil(split.detailBars, "the stack carries its pages' frames")
            XCTAssertNotNil(navigation.pageBars.last?.sidebarToggle)

            path.wrappedValue = [2]
            host.runtime.pump.turn()
            XCTAssertEqual(navigation.pageBars.map(\.chrome.title), ["Home", "Page 2"])
            XCTAssertNotNil(navigation.pageBars.last?.sidebarToggle)
            XCTAssertEqual(host.windowTitle, "Page 2")
        }
    }
}
