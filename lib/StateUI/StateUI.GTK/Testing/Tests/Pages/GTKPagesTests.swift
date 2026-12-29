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
final class GTKPagesTests: XCTestCase {
    func testScrollingPastTheBarsShowsOneSubtleLineAtEachEdge() throws {
        try onUIThread {
            let offset = State(wrappedValue: Point(x: 0, y: 0))
            let surface = Color(light: Color(hex: 0xEBEDF1), dark: Color(hex: 0x241E43))
            let host = GTKRuntime.running(reducesMotion: true) {
                ScrollView { Rectangle().fill(surface).height(2400) }
                    .scrollOffset(offset.projectedValue)
                    .ignoresSafeArea(.all)
                    .pageTitle("Status")
                    .toolbar(.bottom) { Text("Ready") }
            }
            let dark = adw_style_manager_get_dark(adw_style_manager_get_default()) != 0
            let bars = try XCTUnwrap(host.window?.pageBars)
            let scroll = try XCTUnwrap(host.views(GTKScrollView.self).first)
            offset.wrappedValue = Point(x: 0, y: 150)
            host.settle { scroll.standing.offset.y > 0 && bars.footHeight > 0 }
            let top = Double(adw_toolbar_view_get_top_bar_height(bars.widget.opaque))
            let bottom = Double(gtk_widget_get_height(bars.widget) - adw_toolbar_view_get_bottom_bar_height(bars.widget.opaque))
            XCTAssertGreaterThan(top, 0)
            let scale = Int(max(1, gtk_widget_get_scale_factor(bars.widget)))
            let pixel = 1.0 / Double(scale)
            for (edge, step) in [(top, pixel), (bottom - pixel, -pixel)] {
                let points = (0..<7).map { (80.0, edge + Double($0) * step) }
                let colors = try XCTUnwrap(GTKTestHost.drawing(of: bars.widget, at: points, scale: scale))
                guard let line = colors.first, let base = colors.last else { return XCTFail("No bar pixels") }
                XCTAssertTrue(colors.dropFirst().allSatisfy { $0 == base }, "no shadow beyond the edge: \(colors)")
                let change = base == 0 ? Int(line >> 24) : (Int(line & 255) - Int(base & 255)) * (dark ? 1 : -1)
                XCTAssertTrue((1...30).contains(change), "subtle contrast against the background: \(colors)")
            }
        }
    }

    /// Each page of a stack stands in a frame with its own header bar, named as the page says; the top page names
    /// the window; the user's back takes the top page off the path.
    func testAStacksPagesCarryTheirHeaderBarsAndTheWayBack() throws {
        try onUIThread {
            let path = State(wrappedValue: [Int]())
            let host = GTKRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root")
                } destination: { number in
                    TitledPage(title: "Detail \(number)")
                }
            }
            let navigation = try XCTUnwrap(host.views(GTKNavigationStackView.self).first)
            XCTAssertEqual(navigation.pageBars.map(\.chrome.title), ["Root"])
            XCTAssertEqual(host.windowTitle, "Root")
            XCTAssertFalse(host.goBack(), "no way back from the root")

            path.wrappedValue.append(7)
            host.runtime.pump.turn()
            XCTAssertEqual(navigation.pageBars.map(\.chrome.title), ["Root", "Detail 7"])
            XCTAssertEqual(navigation.visiblePageTitle, "Detail 7", "GTK shows the pushed page")
            XCTAssertEqual(host.windowTitle, "Detail 7")

            XCTAssertTrue(host.goBack())
            XCTAssertEqual(path.wrappedValue, [], "the user's back pops the page")
            XCTAssertEqual(navigation.pageBars.map(\.chrome.title), ["Root"])
            XCTAssertEqual(host.windowTitle, "Root")
        }
    }

    /// A page that says no title still stands named - libadwaita asks every page for the name its back button and
    /// assistive technology read: the application's, where it has one.
    func testAPageSayingNoTitleStandsNamed() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in
                    Text("Untitled")
                }
            }
            let navigation = try XCTUnwrap(host.views(GTKNavigationStackView.self).first)
            XCTAssertEqual(navigation.visiblePageTitle?.isEmpty, false, "the chrome named the page nothing")
        }
        XCTAssertEqual(GTKNavigationStackView.name(ofPage: "Detail", application: "Notes"), "Detail")
        XCTAssertEqual(GTKNavigationStackView.name(ofPage: "", application: "Notes"), "Notes")
        XCTAssertEqual(GTKNavigationStackView.name(ofPage: "", application: ""), " ")
    }

    /// A push: the root navigates from and disappears, then the pushed page appears and is navigated to; a pop the
    /// other way - every phase rendered before the next is heard.
    func testAPushAndAPopAreHeardByThePagesInOrder() {
        onUIThread {
            let path = State(wrappedValue: [Int]())
            let log = Received<String>()
            let host = GTKRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root", log: log)
                } destination: { _ in
                    TitledPage(title: "Pushed", log: log)
                }
            }
            XCTAssertEqual(log.values, ["Root appearing", "Root navigatedTo"])

            log.values = []
            path.wrappedValue.append(1)
            host.runtime.pump.turn()
            XCTAssertEqual(log.values, [
                "Root disappearing", "Root navigatedFrom",
                "Pushed appearing", "Pushed navigatedTo",
            ])

            // The popped page hears it disappears as it leaves the tree, then the page beneath comes back.
            log.values = []
            XCTAssertTrue(host.goBack())
            XCTAssertEqual(log.values, ["Pushed disappearing", "Root appearing", "Root navigatedTo"])
        }
    }

    /// A page shown by itself stands in the window's own frame, its header bar the window's title bar.
    func testAPageByItselfStandsInAFrameWithItsHeaderBar() throws {
        try onUIThread {
            let host = GTKRuntime.running { TitledPage(title: "Alone") }
            let bars = try XCTUnwrap(host.window?.pageBars)

            XCTAssertEqual(bars.chrome.title, "Alone")
            XCTAssertEqual(host.windowTitle, "Alone")
            XCTAssertTrue(gtk_widget_get_parent(bars.page.widget) != nil, "the page stands in the frame")
        }
    }

    /// The visible page's actions stand at its header bar's end in their order, the overflow's behind the
    /// bar's menu; choosing one runs its handler, and one that cannot be chosen runs nothing.
    func testThePagesActionsFollowTheirOrder() throws {
        try onUIThread {
            let heard = Received<String>()
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Notes", actions: [
                        ToolbarButton("Delete").placement(at: .overflow).onClicked { heard.values.append("delete") },
                        ToolbarButton("Add").isEnabled(false).onClicked { heard.values.append("add") },
                        ToolbarButton("Save").onClicked { heard.values.append("save") },
                    ])
                } destination: { _ in
                    TitledPage(title: "Note")
                }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            XCTAssertEqual(bars.buttons.map(\.text), ["Add", "Save"])
            XCTAssertEqual(bars.overflowButtons.map(\.text), ["Delete"])
            XCTAssertEqual(gtk_widget_get_sensitive(bars.buttons[0].widget), 0, "Add cannot be chosen")

            for button in bars.buttons + bars.overflowButtons where gtk_widget_get_sensitive(button.widget) != 0 {
                button.click()
            }
            host.runtime.pump.turn()
            XCTAssertEqual(heard.values, ["save", "delete"])
        }
    }

    /// GNOME keeps no Edit menu of its own: one a page joins holds the field's undoing, clipboard and selection, and
    /// they act on the words the user typed into, though the menu takes the focus as it opens.
    func testTheEditMenuActsOnTheWordsTypedInto() throws {
        try onUIThread {
            let words = State(wrappedValue: "hello")
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    VStack {
                        TextField(words.projectedValue)
                        Button("Other")
                    }
                    .menuBar { Menu("Edit") { Button("Find") }.joins(.edit) }
                    .pageTitle("Notes")
                } destination: { _ in
                    Text("Note")
                }
            }
            let field = try XCTUnwrap(host.views(GTKTextFieldView.self).first)
            gtk_widget_grab_focus(field.widget)
            host.settle { false }
            gtk_widget_grab_focus(host.views(GTKButtonView.self)[0].widget)
            host.settle { false }
            XCTAssertNotNil(host.window?.typed, "the window keeps the words typed into")
            let main = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last?.mainMenu)
            @MainActor func choose(_ command: EditCommand) throws {
                let named = main.menu.edits[command]
                let name = try XCTUnwrap(named, "the Edit menu holds \(command)")
                XCTAssertNotEqual(
                    gtk_widget_activate_action_variant(main.button, main.menu.group + "." + name, nil), 0,
                    "the menu's action \(name) runs")
            }

            XCTAssertEqual(Set(main.menu.edits.values).count, EditCommand.allCases.count, "each entry its own action")
            XCTAssertEqual(main.menu.items.count, 1, "the application's Find, apart from them")
            XCTAssertNil(main.menu.items.keys.first { main.menu.edits.values.contains($0) })

            gtk_editable_select_region(field.widget.opaque, 0, 0)
            try choose(.selectAll)
            try choose(.cut)
            host.settle { words.wrappedValue.isEmpty }
            XCTAssertEqual(words.wrappedValue, "", "the words cut")
            try choose(.paste)
            host.settle { words.wrappedValue == "hello" }
            XCTAssertEqual(words.wrappedValue, "hello", "the clipboard's words pasted back")
            try choose(.undo)
            host.settle { words.wrappedValue.isEmpty }
            XCTAssertEqual(words.wrappedValue, "", "the paste undone")
        }
    }

    /// The overflow's menu stands before the main menu at the bar's end, whichever of them changed last.
    func testTheOverflowStandsBeforeTheMainMenu() throws {
        try onUIThread {
            let more = State(wrappedValue: false)
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes")
                        .toolbar {
                            Button("Later").placement(at: .overflow)
                            if more.wrappedValue { Button("Sooner").placement(at: .overflow) }
                        }
                        .menuBar { Menu("File") { Button("Open") } }
                        .pageTitle("Notes")
                } destination: { _ in
                    Text("Note")
                }
            }
            more.wrappedValue = true
            host.runtime.pump.turn()

            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            XCTAssertEqual(bars.overflowButtons.count, 2)
            XCTAssertEqual(gtk_widget_get_last_child(bars.endBox), bars.mainMenu?.button, "the main menu stands last")
        }
    }

    /// A page's title stands at the start of its header bar, after the way back and the sidebar's toggle and before
    /// the page's leading actions - the bar's middle left empty - on every page.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    func testAPagesTitleStandsAtTheBarsStart() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes")
                        .toolbar { Button("Keep").placement(at: .start) }
                        .pageTitle("Notes")
                } destination: { _ in
                    Text("Note")
                }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            let title = bars.titleWidget
            let keep = try XCTUnwrap(bars.buttons.first)

            XCTAssertNotEqual(adw_header_bar_get_title_widget(bars.header.opaque), title, "not in the middle")
            XCTAssertEqual(gtk_widget_get_next_sibling(title), bars.leadingGroups, "just before the leading actions")
            var from = graphene_point_t(x: 0, y: 0), at = graphene_point_t(x: 0, y: 0), keepAt = graphene_point_t(x: 0, y: 0)
            host.layOut()
            _ = gtk_widget_compute_point(title, bars.header, &from, &at)
            _ = gtk_widget_compute_point(keep.widget, bars.header, &from, &keepAt)
            XCTAssertLessThan(at.x, keepAt.x, "the title first")
        }
    }

    /// A group its author declares stands joined - one rounded ground, libadwaita's linked buttons, each lit alone
    /// under the pointer - and a button declared alone stands bare.
    /// Design: docs/design/platforms/gtk/pages.md#the-chrome
    func testAGroupsButtonsStandJoined() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes")
                        .toolbar {
                            ToolbarGroup {
                                Button("Keep")
                                Button("Restore").isEnabled(false)
                                Button("Reset")
                            }
                            Button("Share")
                        }
                        .pageTitle("Notes")
                } destination: { _ in
                    Text("Note")
                }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            XCTAssertEqual(bars.buttons.count, 4)
            guard bars.buttons.count == 4 else { return }
            let (group, lone) = (gtk_widget_get_parent(bars.buttons[0].widget)!, gtk_widget_get_parent(bars.buttons[3].widget)!)

            XCTAssertEqual(gtk_widget_get_parent(bars.buttons[2].widget), group, "one box")
            XCTAssertNotEqual(gtk_widget_has_css_class(group, "linked"), 0, "joined")
            XCTAssertEqual(gtk_box_get_spacing(group.of(GtkBox.self)), 0, "touching")
            XCTAssertEqual(gtk_widget_has_css_class(lone, "linked"), 0, "bare")

            // One ground under the three: across its middle, and just under its top where two buttons meet - their
            // corners square there - every point is drawn, none left to the bar; its outer corners stay round.
            host.layOut()
            let (width, height) = (Int(gtk_widget_get_width(group)), Double(gtk_widget_get_height(group)))
            let drawn = { (y: Double, from: Int) in
                GTKTestHost.pixels(of: group, at: (from..<(width - from)).map { (Double($0), y) }).map { $0 >> 24 }
            }
            XCTAssertGreaterThan(width, 60)
            XCTAssertFalse(drawn(height / 2, 2).contains(0), "one ground across: \(drawn(height / 2, 2))")
            XCTAssertFalse(drawn(1, 9).contains(0), "square where they meet: \(drawn(1, 9))")
            XCTAssertEqual(GTKTestHost.pixels(of: group, at: [(0, 0)]).first.map { $0 >> 24 }, 0, "a round outer corner")
        }
    }

    /// Groups placed behind a bar's More are sections of its menu, a line between two - on the header bar and on
    /// the bar at the page's foot.
    func testGroupsBehindTheOverflowAreSectionsOfItsMenu() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes")
                        .toolbar {
                            ToolbarGroup {
                                Button("Rename")
                                Button("Move")
                            }
                            .placement(at: .overflow)
                            Button("Delete").placement(at: .overflow)
                        }
                        .toolbar(.bottom) {
                            Button("Share").placement(at: .overflow)
                            Button("Print").placement(at: .overflow)
                        }
                        .pageTitle("Notes")
                } destination: { _ in
                    Text("Note")
                }
            }
            let rows = { (list: GTKWidget) in
                GTKTestHost.children(of: list).map { String(cString: gtk_widget_get_css_name($0)) == "separator" ? "-" : "item" }
            }

            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            XCTAssertEqual(rows(bars.overflowListForTesting), ["item", "item", "-", "item"])
            XCTAssertEqual(rows(try XCTUnwrap(bars.bottomToolbar).moreListForTesting), ["item", "-", "item"])
        }
    }

    /// The overflow's button, a picture alone, is named More - its tip, which a screen reader says - as the main
    /// menu's is named.
    func testTheOverflowIsNamedMore() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                TitledPage(title: "Notes", actions: [ToolbarButton("Later").placement(at: .overflow)])
            }
            let bars = try XCTUnwrap(host.window?.pageBars)
            let more = try XCTUnwrap(gtk_widget_get_last_child(bars.endBox))
            XCTAssertEqual(gtk_widget_get_tooltip_text(more).map { String(cString: $0) }, CoreLink().chromeWords.more)
        }
    }

    /// An action with a picture stands on the header bar as an icon named by its title; one whose picture the
    /// application does not hold shows its title, and the overflow's menu shows titles.
    func testAnActionWithAPictureStandsAsAnIcon() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                TitledPage(title: "Notes", actions: [
                    ToolbarButton("Wide").icon("test_wide.png"),
                    ToolbarButton("Lost").icon("missing.png"),
                    ToolbarButton("Later").icon("test_wide.png").placement(at: .overflow),
                ])
            }
            let bars = try XCTUnwrap(host.window?.pageBars)
            let wide = try XCTUnwrap(bars.buttons.first)
            let image = try XCTUnwrap(gtk_button_get_child(wide.widget.of(GtkButton.self)))

            XCTAssertEqual(g_type_name(UnsafeMutablePointer<GTypeInstance>(image.opaque).pointee.g_class.pointee.g_type)
                .map { String(cString: $0) }, "GtkImage")
            XCTAssertNotEqual(gtk_widget_has_css_class(wide.widget, "image-button"), 0)
            XCTAssertEqual(gtk_widget_get_tooltip_text(wide.widget).map { String(cString: $0) }, "Wide")
            XCTAssertEqual(bars.buttons.map(\.text), ["", "Lost"])
            XCTAssertEqual(bars.overflowButtons.map(\.text), ["Later"])
        }
    }

    /// A destructive action is libadwaita's destructive button on the header bar; in the overflow's flat menu its
    /// words take the theme's destructive color, not the white that button writes on its red fill.
    func testADestructiveActionWearsTheThemesDestructiveColor() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                TitledPage(title: "Notes", actions: [
                    ToolbarButton("Remove").role(.destructive),
                    ToolbarButton("Clear").role(.destructive).placement(at: .overflow),
                    ToolbarButton("Later").placement(at: .overflow),
                ])
            }
            let bars = try XCTUnwrap(host.window?.pageBars)
            let remove = try XCTUnwrap(bars.buttons.first)
            XCTAssertNotEqual(gtk_widget_has_css_class(remove.widget, "destructive-action"), 0)

            let colors = bars.overflowButtons.map { button in
                var color = GdkRGBA()
                gtk_widget_get_color(button.widget, &color)
                return color
            }
            XCTAssertEqual(colors.count, 2)
            XCTAssertGreaterThan(colors[0].red - max(colors[0].green, colors[0].blue), 0.3, "Clear's words are red")
            XCTAssertLessThan(abs(colors[1].red - colors[1].green), 0.1, "Later's words are the menu's own")
        }
    }

    /// A stack's bar colors paint the header bar of every page on it, and what stands on the bar.
    func testAStacksBarColorsPaintItsPagesHeaderBars() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Painted")
                } destination: { _ in
                    TitledPage(title: "Next")
                }
                .barBackground(Color(hex: 0xFF0000))
                .barForegroundColor(Color(hex: 0xFFFFFF))
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            host.layOut()

            XCTAssertNotEqual(gtk_widget_has_css_class(bars.header, "stateui-bar-bFF0000FF-fFFFFFFFF"), 0)
            XCTAssertEqual(GTKTestHost.pixels(of: bars.header, at: [(4, 4)]), [0xFFFF_0000])
        }
    }

    /// A page's own background is drawn in the page's box.
    func testAPagesOwnGroundDrawsInItsBox() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Grounded").pageBackground(Color(hex: 0xFF0000))
                } destination: { _ in
                    TitledPage(title: "Next")
                }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            host.layOut()

            // Past the words, where the page's box shows alone.
            let (width, height) = (gtk_widget_get_width(bars.page.widget), gtk_widget_get_height(bars.page.widget))
            XCTAssertEqual(GTKTestHost.pixels(of: bars.page.widget, at: [(Double(width) - 4, Double(height) - 4)]), [0xFFFF_0000])
        }
    }

    /// A page that says no background stands on the one its stack declares for its pages, drawn in the page's box.
    func testAPageStandsOnItsStacksGround() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    TitledPage(title: "Grounded")
                } destination: { _ in
                    TitledPage(title: "Next")
                }
                .pageBackground(Color(hex: 0xFF0000))
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            host.layOut()

            // Past the words, where the page's box shows alone.
            let (width, height) = (gtk_widget_get_width(bars.page.widget), gtk_widget_get_height(bars.page.widget))
            XCTAssertEqual(GTKTestHost.pixels(of: bars.page.widget, at: [(Double(width) - 4, Double(height) - 4)]), [0xFFFF_0000])
        }
    }

    /// Another kind of view made at a stack's root stands there as its page, shown and named; the first kind comes
    /// back the same way.
    func testAnotherViewAtAStacksRootIsShown() throws {
        try onUIThread {
            let searching = State(wrappedValue: false)
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    if searching.wrappedValue {
                        SearchingPage()
                    } else {
                        TitledPage(title: "Reader")
                    }
                } destination: { _ in TitledPage(title: "Next") }
            }
            let navigation = try XCTUnwrap(host.views(GTKNavigationStackView.self).first)
            XCTAssertEqual(navigation.visiblePageTitle, "Reader")

            searching.wrappedValue = true
            host.settle { navigation.visiblePageTitle == "Search" }
            XCTAssertEqual(navigation.visiblePageTitle, "Search")
            XCTAssertEqual(navigation.pageBars.map(\.chrome.title), ["Search"])
            XCTAssertNotNil(navigation.pageBars.first?.chrome.search)
            XCTAssertEqual(host.windowTitle, "Search")

            searching.wrappedValue = false
            host.settle { navigation.visiblePageTitle == "Reader" }
            XCTAssertEqual(navigation.pageBars.map(\.chrome.title), ["Reader"])
            XCTAssertEqual(host.windowTitle, "Reader")
        }
    }

    /// A page that refuses the way back offers none: the host's way back leaves it, as the bar shows no back button.
    func testAPageRefusingTheWayBackKeepsItsPlace() {
        onUIThread {
            let path = State(wrappedValue: [1])
            let host = GTKRuntime.running {
                NavigationStack(path.projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in
                    TitledPage(title: "Signed in", hidesBack: true)
                }
            }
            host.settle { host.windowTitle == "Signed in" }

            XCTAssertFalse(host.goBack(), "no way back")
            XCTAssertEqual(path.wrappedValue, [1])
        }
    }

    /// The switcher shows the tabs in the tree's order: a tab added between two stands between them, not last.
    func testTheSwitcherShowsTheTabsInTheTreesOrder() throws {
        try onUIThread {
            let tabs = State(wrappedValue: ["A", "C"])
            let host = GTKRuntime.running {
                TabView(tabs.wrappedValue) { name in TitledPage(title: name).pageTitle(name) }
            }
            let view = try XCTUnwrap(host.views(GTKTabView.self).first)
            let titles = { Self.switcherTitles(view) }
            host.settle { titles() == ["A", "C"] }

            tabs.wrappedValue = ["A", "B", "C"]
            host.settle { titles().count == 3 }
            XCTAssertEqual(titles(), ["A", "B", "C"])

            tabs.wrappedValue = ["C", "A"]
            host.settle { titles().count == 2 }
            XCTAssertEqual(titles(), ["C", "A"])
        }
    }

    /// The words the tab view's bar shows, in its order.
    @MainActor
    private static func switcherTitles(_ view: GTKTabView) -> [String] {
        GTKDriver.faces(of: view.switcher).map(\.words)
    }

    /// A tab that is a stack shows one bar, the stack's page's, the tabs beneath it: the tabs' frame shows none over
    /// it.
    func testATabThatIsAStackShowsOneBar() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                TabView([0, 1]) { tab in
                    if tab == 0 {
                        NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                            TitledPage(title: "Inbox")
                        } destination: { _ in TitledPage(title: "Message") }
                        .pageTitle("Mail")
                    } else {
                        TitledPage(title: "Settings")
                    }
                }
            }
            host.layOut()
            let window = try XCTUnwrap(host.window).widget
            let bars = { GTKTestHost.descendants(of: window).filter {
                GTKTestHost.holds($0, adw_header_bar_get_type()) && gtk_widget_get_mapped($0) != 0
                    && gtk_widget_get_height($0) > 0
            } }
            host.settle { bars().count == 1 }

            XCTAssertEqual(bars().count, 1, "the stack's page's bar alone")
            let switcher = try XCTUnwrap(host.views(GTKTabView.self).first?.switcher)
            XCTAssertNotEqual(gtk_widget_get_mapped(switcher.widget), 0, "the tabs beneath it")
        }
    }

    /// A tab that is a stack shows its tabs again after another tab - the tabs the detail of a sidebar view, as the
    /// Gallery's: the tabs stood on the detail's frame meanwhile, and the stack's page, which held them before, takes
    /// them back.
    func testATabThatIsAStackTakesItsTabsBack() throws {
        try onUIThread {
            let tab = State(wrappedValue: 0)
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TabView([0, 1]) { which in
                        if which == 0 {
                            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                                TitledPage(title: "Inbox")
                            } destination: { _ in TitledPage(title: "Message") }
                            .pageTitle("Mail")
                        } else {
                            TitledPage(title: "Settings")
                        }
                    }
                    .selection(tab.projectedValue)
                }
            }
            host.layOut()
            let tabs = try XCTUnwrap(host.views(GTKTabView.self).first)
            let shown = { gtk_widget_get_mapped(tabs.switcher.widget) != 0 }
            host.settle { shown() }

            tabs.selectByUser(1)
            host.layOut()
            host.settle { tab.wrappedValue == 1 && shown() }
            XCTAssertTrue(shown(), "the tabs over the other tab")

            tabs.selectByUser(0)
            host.layOut()
            host.settle { tab.wrappedValue == 0 && shown() }
            XCTAssertTrue(shown(), "the tabs back over the stack's page")
        }
    }

    /// A tabbed view's bar goes to the stack's page at once as a tab that is a stack is selected: hidden with the tab's
    /// page, never slid away by libadwaita's reveal, which jumped the page by the bar's height.
    func testATabbedViewsBarGoesToTheStacksPageAtOnce() throws {
        try onUIThread {
            let tab = State(wrappedValue: 1)
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    TabView([0, 1]) { which in
                        if which == 0 {
                            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                                TitledPage(title: "Inbox")
                            } destination: { _ in TitledPage(title: "Message") }
                            .pageTitle("Mail")
                        } else {
                            TitledPage(title: "Settings")
                        }
                    }
                    .selection(tab.projectedValue)
                }
            }
            host.layOut()
            let window = try XCTUnwrap(host.window).widget
            let slidAway = { GTKTestHost.descendants(of: window).filter {
                GTKTestHost.holds($0, adw_toolbar_view_get_type()) && adw_toolbar_view_get_reveal_top_bars($0.opaque) == 0
            }.count }
            let tabs = try XCTUnwrap(host.views(GTKTabView.self).first)

            tabs.selectByUser(0)
            host.settle { tab.wrappedValue == 0 }
            GTKTestHost.pump(0.2)

            XCTAssertEqual(slidAway(), 0, "a bar slid away over the stack")
        }
    }

    /// A sheet asks libadwaita's dialog for its page's size - here the least, its words few - and one holding a
    /// stack, whose pages come and go, the standard size, held within the window.
    func testASheetAsksTheSizeOfItsPageAndAStackTheStandard() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) { Text("A note") }
            }
            let controller = try XCTUnwrap(host.windows.first)
            host.settle { controller.sheets.count == 1 }
            let dialog = try XCTUnwrap(controller.sheets.first?.sheet.dialog)
            XCTAssertEqual([adw_dialog_get_content_width(dialog), adw_dialog_get_content_height(dialog)], [320, 180])

            let stacked = GTKRuntime.running {
                Text("Beneath").sheet(isPresented: State(wrappedValue: true).projectedValue) {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) { Text("Root") } destination: { _ in Text("Next") }
                }
            }
            let stackController = try XCTUnwrap(stacked.windows.first)
            stacked.settle { stackController.sheets.count == 1 }
            let stackDialog = try XCTUnwrap(stackController.sheets.first?.sheet.dialog)
            let window = stackController.window.widget
            XCTAssertEqual(
                [adw_dialog_get_content_width(stackDialog), adw_dialog_get_content_height(stackDialog)],
                [min(560, gtk_widget_get_width(window) - 48), min(480, gtk_widget_get_height(window) - 48)])
        }
    }

    /// A sheet is libadwaita's dialog over the window, its page in a frame of its own; the user closing it - Escape,
    /// its close button - writes false onto its state, and the program's close tells nothing.
    func testASheetTheUserClosesWritesItsState() throws {
        try onUIThread {
            let (first, second) = (State(wrappedValue: true), State(wrappedValue: true))
            let host = GTKRuntime.running {
                TitledPage(title: "Beneath")
                    .sheet(isPresented: first.projectedValue) {
                        TitledPage(title: "Sheet 1")
                            .sheet(isPresented: second.projectedValue) { TitledPage(title: "Sheet 2") }
                    }
            }
            let controller = try XCTUnwrap(host.windows.first)
            host.settle { controller.sheets.count == 2 }
            XCTAssertEqual(controller.sheets.map { String(cString: adw_dialog_get_title($0.sheet.dialog)) }, ["Sheet 1", "Sheet 2"])
            let window = controller.window.widget.of(AdwApplicationWindow.self)
            XCTAssertTrue(adw_application_window_get_visible_dialog(window) == controller.sheets[1].sheet.dialog,
                          "the top sheet shows")

            // libadwaita says a dialog closed once its sheet has gone, which a window behind another, drawn no
            // frames, never gets to by itself: the close is told as libadwaita tells it.
            GTKTestHost.emit(OpaquePointer(controller.sheets[1].sheet.dialog), "closed")
            host.settle { !second.wrappedValue }
            XCTAssertEqual([first.wrappedValue, second.wrappedValue], [true, false], "the user's close")

            first.wrappedValue = false
            host.settle { controller.sheets.isEmpty }
            XCTAssertEqual([first.wrappedValue, second.wrappedValue], [false, false], "the program's close heard by nobody")
        }
    }

    /// A window the tree closes takes its sheets with it - libadwaita, asked to close a window a dialog stands over,
    /// closes the dialog alone and keeps the window.
    func testAWindowTheTreeClosesTakesItsSheets() throws {
        try onUIThread {
            let host = GTKRuntime.running(application: { SheetedApplication() })
            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.settle { host.windows.count == 2 && host.windows[1].sheets.count == 1 }
            let sheeted = try XCTUnwrap(host.windows.last?.window.widget)
            g_object_ref(UnsafeMutableRawPointer(sheeted))
            defer { g_object_unref(UnsafeMutableRawPointer(sheeted)) }
            XCTAssertNotEqual(gtk_widget_get_visible(sheeted), 0, "shown, its sheet over it")

            host.views(GTKButtonView.self)[1].click()
            host.settle { host.windows.count == 1 && gtk_widget_get_visible(sheeted) == 0 }
            XCTAssertEqual(gtk_widget_get_visible(sheeted), 0, "the window closed, its sheet with it")
        }
    }

    /// A window the tree closes while a question stands over it closes, the question with it.
    func testAWindowTheTreeClosesTakesItsQuestion() throws {
        try onUIThread {
            let host = GTKRuntime.running(application: { SheetedApplication(asks: true) })
            try XCTUnwrap(host.views(GTKButtonView.self).first).click()
            host.settle { host.windows.count == 2 && host.visibleDialog(over: host.windows[1].window) != nil }
            let asking = try XCTUnwrap(host.windows.last?.window.widget)
            g_object_ref(UnsafeMutableRawPointer(asking))
            defer { g_object_unref(UnsafeMutableRawPointer(asking)) }

            host.views(GTKButtonView.self)[1].click()
            host.settle { host.windows.count == 1 && gtk_widget_get_visible(asking) == 0 }
            XCTAssertEqual(gtk_widget_get_visible(asking), 0, "the window closed, its question with it")
        }
    }

    /// A sheet beneath another given another page comes over it, as a page presented anew: the sheets from the
    /// change up leave and come again, so the last shown is the one on top - each holding its page, which a sheet
    /// leaving lets go of at once.
    func testASheetGivenAnotherPageComesOverTheOthers() throws {
        try onUIThread {
            let (note, shows) = (State<Int?>(wrappedValue: 1), State(wrappedValue: false))
            let host = GTKRuntime.running {
                VStack {
                    Text("Notes").sheet(item: note.projectedValue) { number in TitledPage(title: "Sheet \(number)") }
                    Text("More").sheet(isPresented: shows.projectedValue) { TitledPage(title: "Sheet 2") }
                }
            }
            let controller = try XCTUnwrap(host.windows.first)
            host.settle { controller.sheets.count == 1 }
            shows.wrappedValue = true
            host.settle { controller.sheets.count == 2 }

            note.wrappedValue = 3
            host.settle { controller.sheets.map { String(cString: adw_dialog_get_title($0.sheet.dialog)) } == ["Sheet 2", "Sheet 3"] }

            XCTAssertEqual(controller.sheets.map { String(cString: adw_dialog_get_title($0.sheet.dialog)) }, ["Sheet 2", "Sheet 3"])
            let window = controller.window.widget.of(AdwApplicationWindow.self)
            XCTAssertTrue(adw_application_window_get_visible_dialog(window) == controller.sheets[1].sheet.dialog,
                          "the last shown on top")
            for (_, sheet) in controller.sheets {
                XCTAssertTrue(
                    gtk_widget_is_ancestor(sheet.page.widget, sheet.dialog.of(GtkWidget.self)) != 0,
                    "a sheet come again shows its page")
            }
        }
    }

    /// A bar painted with no color written for its words stands them light on a dark band and dark on a light one.
    func testABarsWordsFollowHowDarkItIs() throws {
        try onUIThread {
            let bands: [(band: UInt32, words: Color)] = [(0x000080, .white), (0xFFFF00, .black)]
            for (band, words) in bands {
                let host = GTKRuntime.running {
                    NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                        TitledPage(title: "Painted")
                    } destination: { _ in TitledPage(title: "Next") }
                    .barBackground(Color(hex: band))
                }
                let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
                host.layOut()

                var color = GdkRGBA()
                gtk_widget_get_color(bars.header, &color)
                let shade = { (value: Float) in Int((value * 255).rounded()) }
                XCTAssertEqual(
                    Color(red: shade(color.red), green: shade(color.green), blue: shade(color.blue)), words,
                    "0x\(String(band, radix: 16))")
            }
        }
    }

    /// A header bar takes the colors the stack around the page it shows declares.
    func testAHeaderBarTakesTheColorsItsPathDeclares() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("under a painted bar")
                } destination: { _ in Text("Next") }
                .barBackground(Color(hex: 0x00FF00))
                .barForegroundColor(Color(hex: 0xFFFFFF))
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            host.settle { gtk_widget_has_css_class(bars.header, "stateui-bar-b00FF00FF-fFFFFFFFF") != 0 }

            XCTAssertNotEqual(gtk_widget_has_css_class(bars.header, "stateui-bar-b00FF00FF-fFFFFFFFF"), 0)
        }
    }

    func testSearchStaysWithTheRootPageWhenAnotherPageIsPushed() throws {
        try onUIThread {
            let path = State(wrappedValue: [Int]())
            let host = GTKRuntime.running {
                NavigationStack(path.projectedValue) {
                    SearchingPage()
                } destination: { _ in
                    TitledPage(title: "Result")
                }
            }
            let navigation = try XCTUnwrap(host.views(GTKNavigationStackView.self).first)
            let root = try XCTUnwrap(navigation.pageBars.first)
            let field = try XCTUnwrap(root.chrome.search)

            path.wrappedValue = [1]
            host.runtime.pump.turn()
            XCTAssertNil(navigation.pageBars.last?.chrome.search)
            XCTAssertEqual(navigation.pageBars.last?.chrome.title, "Result")
            XCTAssertIdentical(root.chrome.search, field)
        }
    }

    /// A BAR WITH NO ROOM KEEPS ITS FIRST GROUPS: a window the user narrowed below what its bar's groups ask - a
    /// sidebar view's, which libadwaita lets stand narrower than what it holds - has its header bar stand the first
    /// in reading order and the rest behind More, every button within the bar, the window's own among them; given
    /// its room back, they all come back.
    func testABarWithNoRoomKeepsItsFirstGroups() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                SidebarView {
                    TitledPage(title: "Menu")
                } detail: {
                    CrowdedBarPage()
                }
                .showsSidebar(State(wrappedValue: false).projectedValue)
            }
            let window = try XCTUnwrap(host.window).widget
            let bars = try XCTUnwrap(host.views(GTKSidebarView.self).first?.detailBars)
            let least = { () -> Int32 in
                var least: Int32 = 0
                gtk_widget_measure(bars.header, GTK_ORIENTATION_HORIZONTAL, -1, &least, nil, nil, nil)
                return least
            }
            for _ in 0..<3 { GTKTestHost.layOut(window, width: 1600, height: 600) }
            XCTAssertTrue(bars.overflowButtons.isEmpty, "a wide window: every group on the bar")
            let wide = least()

            for _ in 0..<3 { GTKTestHost.layOut(window, width: 700, height: 600) }
            XCTAssertGreaterThan(wide, gtk_widget_get_width(window) - gtk_widget_get_width(bars.header),
                                 "the groups ask more than the narrowed window leaves the bar")
            // Past which widget around it the bar runs, unseen there - but for the pixel of its own edge a header
            // bar stands past its toolbar on each side.
            let overrun = { () -> [String] in
                var past: [String] = []
                var around = gtk_widget_get_parent(bars.header)
                while let each = around {
                    var from = graphene_point_t(x: 0, y: 0)
                    var to = graphene_point_t(x: 0, y: 0)
                    _ = gtk_widget_compute_point(bars.header, each, &from, &to)
                    if Int32(to.x.rounded(.down)) + gtk_widget_get_width(bars.header) > gtk_widget_get_width(each) + 1 {
                        past.append(String(cString: g_type_name_from_instance(each.of(GTypeInstance.self))))
                    }
                    around = gtk_widget_get_parent(each)
                }
                return past
            }
            XCTAssertEqual(overrun(), [], "the bar within everything around it, the window too")
            XCTAssertLessThanOrEqual(least(), gtk_widget_get_width(bars.header), "every button within the bar")
            let behind = bars.overflowButtons.map(\.text)
            XCTAssertEqual(behind.last, "Duplicate", "the last group leaves first: \(behind)")
            XCTAssertFalse(behind.contains("Save"), "the first group stays on the bar")

            for _ in 0..<3 { GTKTestHost.layOut(window, width: 1600, height: 600) }
            XCTAssertTrue(bars.overflowButtons.isEmpty, "given room, every group back on the bar")
        }
    }

    /// A page that hides its navigation bar shows no header bar.
    func testAPageWithoutANavigationBarShowsNoHeaderBar() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [1]).projectedValue) {
                    TitledPage(title: "Root")
                } destination: { _ in
                    TitledPage(title: "Bare", actions: [ToolbarButton("Save")], hidesBar: true)
                }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            XCTAssertFalse(bars.chrome.showsBar)
            XCTAssertEqual(adw_toolbar_view_get_reveal_top_bars(bars.widget.opaque), 0)
        }
    }

    /// A tab's page refusing the way back refuses GTK's own for the tabs a stack pushed; another tab gives it back.
    func testAPushedTabsPageCanRefuseTheNativeWayBack() throws {
        try onUIThread {
            let path = State(wrappedValue: [1])
            let tab = State(wrappedValue: 0)
            let host = GTKRuntime.running(reducesMotion: true) {
                NavigationStack(path.projectedValue) {
                    Text("Home")
                } destination: { _ in
                    TabView([0, 1]) { index in
                        Text("Step \(index)")
                            .showsBackButton(index != 0)
                    }
                    .selection(tab.projectedValue)
                }
            }
            defer { host.finish() }

            let stack = try XCTUnwrap(
                host.views(GTKNavigationStackView.self).first)
            let top = try XCTUnwrap(stack.stack.last)

            XCTAssertFalse(top.bars.chrome.offersBack,
                           "the tabs restored Back over the page's refusal")
            XCTAssertEqual(
                adw_navigation_page_get_can_pop(
                    top.page.of(AdwNavigationPage.self)), 0,
                "GTK still permits the pop")

            tab.wrappedValue = 1
            host.runtime.pump.turn()
            XCTAssertTrue(top.bars.chrome.offersBack)
            XCTAssertNotEqual(
                adw_navigation_page_get_can_pop(
                    top.page.of(AdwNavigationPage.self)), 0)
        }
    }
}

/// A page with a title, maybe a log of its phases, the actions it puts on its header bar, and whether it hides its
/// navigation bar.
struct TitledPage: View {
    let title: String
    var log: Received<String>? = nil
    var actions: [ToolbarButton] = []
    var hidesBar = false
    var hidesBack = false

    var body: some View {
        Text(title)
            .toolbar { actions }
            .pageTitle(title)
            .showsNavigationBar(!hidesBar)
            .showsBackButton(!hidesBack)
            .loggingPhases(log, as: title)
    }
}

/// A page with search on its bar.
private struct SearchingPage: View {
    @State private var query = ""

    var body: some View {
        let query = $query
        return Text("Results")
            .toolbar { SearchField(query).placeholder("Search") }
            .pageTitle("Search")
    }
}

/// An application whose page opens a window showing a sheet - or, `asks`, a question - and closes it.
private struct SheetedApplication: Application {
    var asks = false

    var body: some Scene { SheetedScene(asks: asks) }
}

private struct SheetedScene: Scene {
    let asks: Bool

    var body: some Scene {
        WindowGroup { SheetedOpeningPage() }
        Window(WindowKind("pages.sheeted")) {
            if asks {
                AskingSheetedPage()
            } else {
                SheetedPage()
            }
        }
    }
}

/// The sheeted window's page asking the user over its own window as it is made.
private struct AskingSheetedPage: View {
    @Environment(\.window) private var window

    var body: some View {
        let window = self.window
        return Text("Asking").onCreated { _ = try await window.confirm("Keep?", message: "", accept: "Keep", cancel: "Drop") }
    }
}

private struct SheetedOpeningPage: View {
    @Environment(\.application) private var application

    var body: some View {
        let application = self.application
        return VStack {
            Button("Open", policy: .ignoreWhileRunning) {
                try await application.openWindow(WindowKind("pages.sheeted"))
            }
            Button("Close", policy: .ignoreWhileRunning) {
                try await application.closeWindow(WindowKind("pages.sheeted"))
            }
        }
    }
}

private struct SheetedPage: View {
    @State private var shows = true

    var body: some View {
        TitledPage(title: "Beneath").sheet(isPresented: $shows) { TitledPage(title: "Sheet 1") }
    }
}

/// A page whose bar holds more groups of words than a narrow window has room for.
private struct CrowdedBarPage: View {
    var body: some View {
        Text("Crowded")
            .pageTitle("Crowded")
            .toolbar {
                ToolbarGroup {
                    Button("Save")
                    Button("Add")
                }
                Button("Sort")
                Button("Favorite")
                ToolbarGroup {
                    Button("Inspector")
                    Button("Home")
                }
                Button("Share")
                Button("Duplicate")
            }
    }
}
