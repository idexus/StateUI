// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import AppKit
@_spi(Host) @testable import StateUI
@_spi(Host) @testable import StateUIHost
@testable import StateUIAppKit
import XCTest

/// A search on a Mac's bars: on the strip at a page's foot or in content a field in the strip's free room, else a
/// magnifier opening it across the strip; on the window's toolbar AppKit's search item, or for a search that always
/// collapses a magnifier standing in its place until it is opened.
@MainActor
final class AppKitBarSearchTests: XCTestCase {
    private let query = State(wrappedValue: "")
    private let wide = State(wrappedValue: 600.0)

    /// A toolbar in content holding a search between two actions, as wide as `wide`.
    private func strip(_ collapse: SearchCollapse = .automatic) throws -> (AppKitRuntime, AppKitBottomToolbar) {
        let (query, wide) = (query, wide)
        let host = AppKitRuntime.running {
            VStack {
                Toolbar {
                    Button("Add") {}.id("add")
                    SearchField(query.projectedValue).placeholder("Search").collapses(collapse).id("search")
                    Button("Sort") {}.id("sort")
                }
                .width(wide.wrappedValue)
                TextField("").id("beside")
            }
        }
        return (host, try XCTUnwrap(host.nativeViews(AppKitBottomToolbar.self).first))
    }

    private func settle(_ host: AppKitRuntime) {
        host.runtime.pump.turn()
        host.windowsForTesting.first?.window?.layoutIfNeeded()
    }

    /// THE FIELD TAKES THE STRIP'S FREE ROOM, the actions written before it before it and those after it after.
    func testTheFieldStandsAmongTheActionsInTheFreeRoom() throws {
        let (host, strip) = try strip()
        defer { host.finish() }
        settle(host)
        let search = try XCTUnwrap(strip.search)
        XCTAssertEqual(search.standing, .field)
        XCTAssertFalse(search.field.isHidden)
        XCTAssertTrue(search.part.button.isHidden)
        XCTAssertGreaterThan(search.field.frame.width, 400, "the room the actions leave")

        let trailing = strip.runs[1].arrangedSubviews
        XCTAssertEqual(trailing.count, 3)
        let places = trailing.map { strip.convert($0.bounds, from: $0) }
        XCTAssertLessThanOrEqual(places[0].maxX, search.field.frame.minX, "Add before it")
        XCTAssertGreaterThanOrEqual(places[2].minX, search.field.frame.maxX, "Sort after it")
        XCTAssertEqual(search.field.frame.midY, strip.bounds.midY, accuracy: 0.5)
    }

    /// WITH NO ROOM IT FOLDS INTO ITS MAGNIFIER, which opens it across the strip holding the keyboard; letting the
    /// keyboard go it folds again where it holds no words, and stands opened where it does.
    func testWithNoRoomItsMagnifierOpensItAcrossTheStrip() throws {
        let (host, strip) = try strip()
        defer { host.finish() }
        wide.wrappedValue = 180
        settle(host)
        let search = try XCTUnwrap(strip.search)
        XCTAssertEqual(search.standing, .folded)
        XCTAssertTrue(search.field.isHidden)
        XCTAssertFalse(search.part.button.isHidden)
        XCTAssertEqual(search.part.button.accessibilityLabel(), CoreLink().chromeWords.search)

        search.part.button.performClick(nil)
        settle(host)
        XCTAssertEqual(search.standing, .opened)
        XCTAssertTrue(strip.runs.allSatisfy(\.isHidden), "across the strip")
        XCTAssertEqual(search.field.frame.width, 180 - 2 * AppKitBottomToolbar.inset, accuracy: 0.5)
        XCTAssertNotNil(search.field.currentEditor(), "holding the keyboard")

        let window = try XCTUnwrap(search.field.window)
        window.makeFirstResponder(nil)
        settle(host)
        XCTAssertEqual(search.standing, .folded)
        XCTAssertFalse(strip.runs.contains { $0.isHidden })

        search.part.button.performClick(nil)
        search.field.typeForTesting("rain")
        window.makeFirstResponder(nil)
        settle(host)
        XCTAssertEqual(query.wrappedValue, "rain")
        XCTAssertEqual(search.standing, .opened, "words nobody sees narrow no page")

        query.wrappedValue = ""
        settle(host)
        XCTAssertEqual(search.standing, .folded, "emptied by the program")
    }

    /// A SEARCH THAT ALWAYS COLLAPSES IS ITS MAGNIFIER HOWEVER WIDE THE STRIP.
    func testASearchThatAlwaysCollapsesIsItsMagnifier() throws {
        let (host, strip) = try strip(.always)
        defer { host.finish() }
        settle(host)
        XCTAssertEqual(strip.search?.standing, .folded)
        XCTAssertLessThan(try XCTUnwrap(strip.search?.part.frame.width), 40)
    }

    /// AT THE TOP the toolbar's own search item stands in the magnifier's place while the search is open.
    func testOnTheToolbarTheMagnifierStandsForTheSearchItem() throws {
        let query = query
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Notes").toolbar { SearchField(query.projectedValue).collapses(.always).id("search") }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        settle(host)
        let bar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        let standing = { bar.toolbar.items.map(\.itemIdentifier).filter {
            [AppKitWindowToolbar.search, AppKitWindowToolbar.searchButton].contains($0)
        } }
        XCTAssertEqual(standing(), [AppKitWindowToolbar.searchButton])

        let button = try XCTUnwrap(bar.toolbar.items.first { $0.itemIdentifier == AppKitWindowToolbar.searchButton })
        XCTAssertEqual(button.label, CoreLink().chromeWords.search)
        _ = button.target?.perform(button.action, with: button)
        settle(host)
        XCTAssertEqual(standing(), [AppKitWindowToolbar.search])
        let field = try XCTUnwrap(bar.toolbar.items.lazy.compactMap { $0 as? NSSearchToolbarItem }.first?.searchField)

        // AppKit begins a search in a window on the screen alone; here the field is handed the keyboard.
        field.window?.makeFirstResponder(field)
        field.window?.makeFirstResponder(nil)
        settle(host)
        XCTAssertEqual(standing(), [AppKitWindowToolbar.searchButton], "empty, it folds")
    }
}
