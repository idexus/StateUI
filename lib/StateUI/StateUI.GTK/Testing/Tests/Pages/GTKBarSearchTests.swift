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
}
