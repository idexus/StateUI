// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import CStateUIGTK
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import XCTest

/// The page's search on its bar, as GNOME's applications stand one: a search bar beneath the header bar holding the
/// field, revealed by the magnifier's toggle, which takes input while the field does.
final class GTKBarSearchTests: XCTestCase {
    func testTheMagnifiersToggleRevealsTheSearchBarHoldingTheField() throws {
        try onUIThread {
            let enabled = State(wrappedValue: false)
            let query = State(wrappedValue: "")
            let host = GTKRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar {
                        SearchField(query.projectedValue).isEnabled(enabled.wrappedValue).id("search")
                    }
                } destination: { _ in Text("Note") }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            let searching = try XCTUnwrap(bars.searchingForTesting, "the page's search stands")
            let field = try XCTUnwrap((host.runtime.tree.root?.first(id: .named("search"))?.native as? GTKElement)?.view)
            XCTAssertTrue(gtk_widget_get_ancestor(field.widget, gtk_search_bar_get_type()) == searching.bar,
                          "the field in the search bar")
            XCTAssertEqual(gtk_search_bar_get_search_mode(searching.bar.opaque), 0, "hidden at first")
            XCTAssertEqual(gtk_widget_get_sensitive(searching.toggle), 0, "the toggle takes no input while the field does not")

            enabled.wrappedValue = true
            host.step()
            XCTAssertEqual(gtk_widget_get_sensitive(searching.toggle), 1, "and takes it with the field")
            gtk_toggle_button_set_active(searching.toggle.of(GtkToggleButton.self), 1)
            host.step()
            XCTAssertEqual(gtk_search_bar_get_search_mode(searching.bar.opaque), 1, "the toggle reveals it")

            // Ended by the toggle - or by Escape, which a connected entry turns into the same search mode off - the
            // search empties its field, and the state with it.
            gtk_editable_set_text(field.widget.opaque, "Ga")
            host.step()
            XCTAssertEqual(query.wrappedValue, "Ga", "typed")
            gtk_toggle_button_set_active(searching.toggle.of(GtkToggleButton.self), 0)
            host.step()
            XCTAssertEqual(query.wrappedValue, "", "the search ended by its toggle empties the state")
        }
    }

    /// ON AN ACTION BAR the search is a field among the bar's actions, in the room they leave: Add before it, Sort
    /// after it. With no room it folds into its magnifier, which opens it across the bar holding the keyboard, until
    /// it lets the keyboard go holding no words; one that always collapses is its magnifier however wide the bar.
    func testOnAnActionBarItTakesTheRoomLeftOrFolds() throws {
        try onUIThread {
            let (query, wide) = (State(wrappedValue: ""), State(wrappedValue: 600.0))
            let collapse = State(wrappedValue: SearchCollapse.automatic)
            let host = GTKRuntime.running(reducesMotion: true) {
                VStack {
                    Toolbar {
                        Button("Add") {}.id("add")
                        SearchField(query.projectedValue).collapses(collapse.wrappedValue).id("search")
                        Button("Sort") {}.id("sort")
                    }
                    .width(wide.wrappedValue)
                    TextField("").id("beside")
                }
            }
            host.layOut()
            let bar = try XCTUnwrap(host.views(GTKToolbarView.self).first).bar
            let search = try XCTUnwrap(bar.search)
            let place = { (widget: GTKWidget) -> (x: Double, width: Double) in
                var at = graphene_point_t(x: 0, y: 0), from = graphene_point_t(x: 0, y: 0)
                _ = gtk_widget_compute_point(widget, bar.widget, &from, &at)
                return (Double(at.x), Double(gtk_widget_get_width(widget)))
            }
            XCTAssertEqual(search.standing, .field)
            let field = place(search.field.widget)
            XCTAssertGreaterThan(field.width, 300, "the room the actions leave")
            XCTAssertEqual(bar.buttons.count, 2)
            XCTAssertLessThan(place(bar.buttons[0].widget).x, field.x, "Add before it")
            XCTAssertGreaterThanOrEqual(place(bar.buttons[1].widget).x, field.x + field.width, "Sort after it")

            wide.wrappedValue = 220
            host.settle { search.standing == .folded }
            XCTAssertEqual(search.standing, .folded)
            XCTAssertNotEqual(gtk_widget_get_mapped(search.button.widget), 0)
            XCTAssertEqual(gtk_widget_get_mapped(search.field.widget), 0)

            search.button.onClicked?()
            host.settle { gtk_widget_get_mapped(search.field.widget) != 0 }
            host.layOut()
            XCTAssertEqual(search.standing, .opened)
            XCTAssertGreaterThan(place(search.field.widget).width, 170, "across the bar")
            XCTAssertEqual(gtk_widget_get_mapped(bar.buttons[0].widget), 0)

            query.wrappedValue = "rain"
            host.runtime.pump.turn()
            search.field.onStandingChanged?(true)
            XCTAssertEqual(search.standing, .opened, "words nobody sees narrow no page")
            query.wrappedValue = ""
            host.runtime.pump.turn()
            search.field.onStandingChanged?(true)
            XCTAssertEqual(search.standing, .folded)

            wide.wrappedValue = 600
            host.settle { search.standing == .field }
            XCTAssertEqual(search.standing, .field, "room again")
            collapse.wrappedValue = .always
            host.settle { search.standing == .folded }
            XCTAssertEqual(search.standing, .folded, "always its magnifier")
        }
    }

    /// ESCAPE ENDS A SEARCH THE USER IS TYPING INTO: its words go and it folds, though its field has the keyboard as the key
    /// comes - and a last letter taken off by the user folds nothing.
    func testEscapeFoldsASearchBeingTypedInto() throws {
        try onUIThread {
            let query = State(wrappedValue: "rain")
            let host = GTKRuntime.running(reducesMotion: true) {
                Toolbar { SearchField(query.projectedValue).collapses(.always) }.width(320)
            }
            defer { host.finish() }
            host.layOut()
            let search = try XCTUnwrap(host.views(GTKToolbarView.self).first?.bar.search)
            XCTAssertEqual(search.standing, .opened, "it began with words")
            gtk_widget_grab_focus(search.field.widget)
            host.settle { search.field.holdsKeyboard }
            XCTAssertTrue(search.field.holdsKeyboard)

            gtk_editable_set_text(search.field.widget.opaque, "")
            host.settle { query.wrappedValue.isEmpty }
            host.layOut()
            XCTAssertEqual(search.standing, .opened, "the last letter taken off under the hand")

            // What GTK's search entry says as Escape is pressed in it.
            var entry = GValue()
            g_value_init(&entry, gtk_search_entry_get_type())
            g_value_set_object(&entry, search.field.widget)
            g_signal_emitv(&entry, g_signal_lookup("stop-search", gtk_search_entry_get_type()), 0, nil)
            g_value_unset(&entry)
            host.layOut()
            XCTAssertEqual(search.standing, .folded, "Escape left it open")
        }
    }

    /// A SEARCH WHOSE BAR MOVES STANDS ON THE OTHER, ITSELF: at the foot in the action bar's row, at the top in the
    /// search bar beneath the header, whichever it came from.
    func testASearchMovesBetweenThePagesBars() throws {
        try onUIThread {
            let (query, edge) = (State(wrappedValue: "rain"), State(wrappedValue: ToolbarEdge.top))
            let host = GTKRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar(edge.wrappedValue) { SearchField(query.projectedValue) }
                } destination: { _ in Text("Note") }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            let held = { (host.runtime.tree.root?.first(type: .toolbarSearchField)?.native as? GTKElement)?.view }
            for stands in [ToolbarEdge.bottom, .top, .bottom] {
                edge.wrappedValue = stands
                host.step()
                let field = try XCTUnwrap(held())
                let holder = try XCTUnwrap(stands == .top ? bars.searchingForTesting?.bar : bars.bottomToolbar?.search?.row)
                XCTAssertNotEqual(gtk_widget_is_ancestor(field.widget, holder), 0, "on the bar at \(stands)")
            }
        }
    }

    /// THE FIELD NEVER LEAVES THE BAR TO BE MEASURED: what stands beside it turning at each letter, its entry stays on
    /// the page - one hidden, if only to be shown again at once, loses the keyboard on GTK's next frame.
    func testTheFieldStaysOnThePageAsItsBarTurns() throws {
        try onUIThread {
            let (query, found) = (State(wrappedValue: ""), State(wrappedValue: 0))
            let host = GTKRuntime.running(reducesMotion: true) {
                VStack {
                    Toolbar {
                        Button("Add") {}
                        SearchField(query.projectedValue)
                        Text("\(found.wrappedValue) found")
                    }
                    .width(600)
                }
            }
            host.layOut()
            let search = try XCTUnwrap(host.views(GTKToolbarView.self).first?.bar.search)
            XCTAssertEqual(search.standing, .field)

            let hidden = UnsafeMutablePointer<Int>.allocate(capacity: 1)
            hidden.initialize(to: 0)
            let counts: @convention(c) (UnsafeMutableRawPointer?, gpointer?) -> Void = { _, data in
                data?.assumingMemoryBound(to: Int.self).pointee += 1
            }
            let entry = UnsafeMutableRawPointer(search.field.widget)
            let heard = g_signal_connect_data(
                entry, "unmap", unsafeBitCast(counts, to: GCallback.self), hidden, nil, GConnectFlags(rawValue: 0))
            defer {
                g_signal_handler_disconnect(entry, heard)
                hidden.deallocate()
            }
            for number in 1...3 {
                found.wrappedValue = number
                host.step()
            }
            XCTAssertEqual(search.standing, .field)
            XCTAssertEqual(hidden.pointee, 0, "the entry hidden under the keyboard")
        }
    }

    /// A FOOT COME BACK STANDS ITS SEARCH BY THE ROOM IT HAS: folded among more actions than fit, and folded again once
    /// a state takes the bar's items away and gives them back.
    func testAFootComeBackFoldsItsSearchAgain() throws {
        try onUIThread {
            let shows = State(wrappedValue: true)
            let host = GTKRuntime.running(reducesMotion: true) {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Notes").pageTitle("Notes").toolbar(.bottom) {
                        if shows.wrappedValue {
                            (0..<12).map { number in Button("A longer action \(number)") {} }
                            SearchField(State(wrappedValue: "").projectedValue)
                        }
                    }
                } destination: { _ in Text("Note") }
            }
            let bars = try XCTUnwrap(host.views(GTKNavigationStackView.self).first?.pageBars.last)
            host.settle { bars.bottomToolbar?.search?.standing == .folded }
            XCTAssertEqual(bars.bottomToolbar?.search?.standing, .folded, "no room at first")

            shows.wrappedValue = false
            host.settle { bars.bottomToolbar?.search == nil }
            shows.wrappedValue = true
            host.settle { bars.bottomToolbar?.search != nil }
            for _ in 0..<3 { host.step() }
            XCTAssertEqual(bars.bottomToolbar?.search?.standing, .folded, "nor as it comes back")
        }
    }

    func testAnActionBarsMagnifierFollowsTheFieldsSensitivity() throws {
        try onUIThread {
            let enabled = State(wrappedValue: false)
            let query = State(wrappedValue: "")
            let host = GTKRuntime.running(reducesMotion: true) {
                VStack {
                    Toolbar {
                        SearchField(query.projectedValue).collapses(.always).isEnabled(enabled.wrappedValue)
                    }
                    .width(400)
                }
            }
            host.layOut()
            let bar = try XCTUnwrap(host.views(GTKToolbarView.self).first).bar
            let search = try XCTUnwrap(bar.search)
            for value in [false, true, false] {
                enabled.wrappedValue = value
                host.step()
                XCTAssertTrue(bar.search === search)
                XCTAssertEqual(gtk_widget_get_sensitive(search.field.widget) != 0, value)
                XCTAssertEqual(gtk_widget_get_sensitive(search.button.widget) != 0, value,
                               "the magnifier follows the same field")
            }
        }
    }

    /// The bar at a sheet's foot fits its search in its own width: the sheet has no header to measure by.
    func testASheetsFootFitsItsSearchWithoutAHeader() throws {
        try onUIThread {
            let query = State(wrappedValue: "")
            let driver = GTKDriver()
            _ = driver.start(clock: nil, reducesMotion: true) {
                Text("Under").sheet(
                    isPresented: State(wrappedValue: true).projectedValue
                ) {
                    Text("Draft").width(360).height(200)
                        .toolbar(.bottom) {
                            SearchField(query.projectedValue).collapses(.always)
                        }
                }
            }
            defer { driver.close() }
            let host = try XCTUnwrap(driver.runtime)
            let frame = try XCTUnwrap(host.windows.first?.sheets.first?.sheet.frame)
            let foot = try XCTUnwrap(frame.bottomToolbar)
            host.settle { gtk_widget_get_width(foot.widget) > 0 }
            XCTAssertGreaterThan(gtk_widget_get_width(foot.widget), 0)
            XCTAssertEqual(gtk_widget_get_visible(frame.header), 0)
            frame.fit()
            let search = try XCTUnwrap(foot.search)
            XCTAssertEqual(search.standing, .folded,
                           "the hidden header gave the foot no room")
            search.button.onClicked?()
            XCTAssertEqual(search.standing, .opened)
        }
    }
}
