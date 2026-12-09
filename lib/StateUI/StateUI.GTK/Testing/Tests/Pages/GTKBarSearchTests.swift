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
}
