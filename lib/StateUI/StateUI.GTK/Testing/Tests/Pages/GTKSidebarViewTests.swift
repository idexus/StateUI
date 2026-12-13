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
                    TitledPage(title: "Detail").menuBar { Menu("File") { Button("Open") } }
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

    /// As the sidebar beside the detail hides and shows in libadwaita's own animation, every box of the detail follows
    /// the slide - a text's growing from the box it stood in to the one it rests in - its words laid out in the box
    /// they rest in from the start and cut by the box on the way; resting, they stand by themselves.
    func testTheDetailsWordsStandWhereTheSidebarRests() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)) }
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let text = try XCTUnwrap(host.views(GTKTextView.self).first { $0.text.hasPrefix("Words") })
            host.settle { split.isPresented && gtk_widget_get_width(text.widget) > 0 }
            guard !split.isCollapsed else { throw XCTSkip("the window collapses the split") }
            for _ in 0..<40 { host.step() }
            // libadwaita slides the sidebar only where GTK animates, which a host the test starts turns off.
            Self.animate(true)
            defer { Self.animate(false) }
            var stood = Double(gtk_widget_get_width(text.widget))

            for (shown, name) in [(false, "out"), (true, "in")] {
                open.wrappedValue = shown
                var (boxes, words): ([Double], [Double]) = ([], [])
                for _ in 0..<60 {
                    host.step()
                    let box = Double(gtk_widget_get_width(text.widget))
                    if boxes.last != box { boxes.append(box) }
                    guard text.wordsFrame != nil else { continue }
                    let laid = Double(gtk_widget_get_width(text.label))
                    if words.last != laid { words.append(laid) }
                }
                let rests = Double(gtk_widget_get_width(text.widget))
                XCTAssertGreaterThan(abs(rests - stood), 100, "sliding \(name), the detail's room changed")
                XCTAssertGreaterThan(boxes.count, 3, "sliding \(name), its box took the widths between: \(boxes)")
                XCTAssertFalse(words.isEmpty, "sliding \(name), its words framed on the way")
                XCTAssertTrue(
                    words.allSatisfy { abs($0 - rests) <= 1 },
                    "sliding \(name), its words laid out at \(words) for \(rests)")
                XCTAssertNil(text.wordsFrame, "sliding \(name), rested, its words stand by themselves")
                XCTAssertNotEqual(
                    gtk_widget_get_overflow(text.widget), GTK_OVERFLOW_HIDDEN, "sliding \(name), nothing cut")
                stood = rests
            }
        }
    }

    /// With animations off, the sidebar beside the detail hidden and shown again: the detail's text rests as tall as
    /// its words in the room it rests in, framed nowhere and cut nowhere - the first frame rests.
    func testWithAnimationsOffTheDetailsWordsRestAsTallAsTheyAre() throws {
        try onUIThread {
            let open = State(wrappedValue: true)
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    VStack { Text(String(repeating: "Words that wrap across the detail. ", count: 12)) }
                }
                .showsSidebar(open.projectedValue)
            }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            let text = try XCTUnwrap(host.views(GTKTextView.self).first { $0.text.hasPrefix("Words") })
            host.settle { split.isPresented && gtk_widget_get_width(text.widget) > 0 }
            guard !split.isCollapsed else { throw XCTSkip("the window collapses the split") }

            for (shown, name) in [(false, "hidden"), (true, "shown"), (false, "hidden again")] {
                open.wrappedValue = shown
                for _ in 0..<10 { host.step() }
                var natural: Int32 = 0
                let width = gtk_widget_get_width(text.widget)
                gtk_widget_measure(text.label, GTK_ORIENTATION_VERTICAL, width, nil, &natural, nil, nil)

                XCTAssertNil(text.wordsFrame, "\(name), its words stand by themselves")
                XCTAssertNotEqual(gtk_widget_get_overflow(text.widget), GTK_OVERFLOW_HIDDEN, "\(name), nothing cut")
                XCTAssertEqual(gtk_widget_get_height(text.widget), natural, "\(name), as tall as its words, \(width) wide")
            }
        }
    }

    /// A page that comes as the sidebar over a collapsed split closes - a group picked from a menu that closes as it
    /// picks - stands its words as tall as they are: over the detail no room travels, and nothing is bound.
    func testAPageComingAsTheSidebarOverTheDetailClosesStandsItsWords() throws {
        try onUIThread {
            let open = State(wrappedValue: false)
            let path = State(wrappedValue: [Int]())
            let host = GTKRuntime.running { NarrowSplit(open: open, path: path) }
            let split = try XCTUnwrap(host.views(GTKSidebarView.self).first)
            host.settle { split.isCollapsed }
            XCTAssertTrue(split.isCollapsed, "the split collapsed, the sidebar over the detail")
            Self.animate(true)
            defer { Self.animate(false) }
            let home = try XCTUnwrap(host.runtime.tree.root?.first(id: .named("home")))
            open.wrappedValue = true
            host.runtime.pump.turn()
            XCTAssertNil(host.runtime.travelingLayouts.boundSize(of: home.mount, offered: nil), "opening over it, unbound")
            for _ in 0..<60 { host.step() }

            path.wrappedValue = [1]
            open.wrappedValue = false
            for _ in 0..<60 { host.step() }
            let text = try XCTUnwrap(host.views(GTKTextView.self).first { $0.text.hasPrefix("Words of a group") })
            var natural: Int32 = 0
            let width = gtk_widget_get_width(text.widget)
            gtk_widget_measure(text.label, GTK_ORIENTATION_VERTICAL, width, nil, &natural, nil, nil)
            XCTAssertNil(text.wordsFrame, "nothing framed")
            XCTAssertEqual(gtk_widget_get_height(text.widget), natural, "as tall as its words, \(width) wide")
        }
    }

    /// Turns GTK's animations on or off for the whole application.
    @MainActor
    private static func animate(_ animates: Bool) {
        var value = GValue()
        g_value_init(&value, g_type_from_name("gboolean"))
        g_value_set_boolean(&value, animates ? 1 : 0)
        g_object_set_property(
            gtk_settings_get_default().map { UnsafeMutablePointer<GObject>($0) }, "gtk-enable-animations", &value)
        g_value_unset(&value)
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

/// A sidebar view in a window too narrow for both panes, its detail a stack the menu picks a group onto.
private struct NarrowSplit: View {
    @Environment(\.window) private var window
    let open: State<Bool>
    let path: State<[Int]>

    var body: some View {
        let window = self.window
        return SidebarView {
            TitledPage(title: "Menu")
        } detail: {
            NavigationStack(path.projectedValue) {
                Text("Words of the home page.").id("home").pageTitle("Home")
            } destination: { _ in
                VStack { Text(String(repeating: "Words of a group the menu picked. ", count: 6)).id("picked") }
                    .pageTitle("Group")
            }
        }
        .showsSidebar(open.projectedValue)
        .onCreated { window.width = 360 }
    }
}
