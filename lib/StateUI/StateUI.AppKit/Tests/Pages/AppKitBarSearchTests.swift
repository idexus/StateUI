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

    func testPressingOutsideAnOpenedSearchLeavesTheFilterInSight() throws {
        let (host, bar) = try strip(.always)
        defer { host.finish() }
        settle(host)
        let search = try XCTUnwrap(bar.search)
        let window = try XCTUnwrap(bar.window)
        for value in ["", "rain"] {
            search.part.button.performClick(nil)
            settle(host)
            search.field.typeForTesting(value)
            XCTAssertTrue(search.field.isEdited)
            window.sendEvent(try XCTUnwrap(NSEvent.mouseEvent(
                with: .leftMouseDown, location: NSPoint(x: 2, y: 2), modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)))
            settle(host)
            XCTAssertFalse(search.field.isEdited)
            XCTAssertEqual(query.wrappedValue, value)
            XCTAssertEqual(search.standing, value.isEmpty ? .folded : .opened)
        }
    }

    func testCancellingAnOpenedSearchFoldsItAndBringsBackTheActions() throws {
        let (host, bar) = try strip(.always)
        defer { host.finish() }
        settle(host)
        let search = try XCTUnwrap(bar.search)
        for value in ["rain", ""] {
            search.part.button.performClick(nil)
            settle(host)
            let field = search.field
            XCTAssertEqual(search.standing, .opened)
            field.typeForTesting("start")
            field.typeForTesting(value)
            settle(host)
            XCTAssertEqual(search.standing, .opened, "deleting a last letter keeps the editor")
            XCTAssertFalse(search.close.isHidden)
            XCTAssertNil((field.cell as? NSSearchFieldCell)?.cancelButtonCell)
            search.close.performClick(nil)
            settle(host)
            XCTAssertEqual(query.wrappedValue, "")
            XCTAssertNil(field.currentEditor())
            XCTAssertEqual(search.standing, .folded)
            XCTAssertTrue(search.close.isHidden)
            XCTAssertFalse(bar.runs.contains { $0.isHidden })
        }
    }

    /// The user's own deleting, through the editor AppKit gives the field: the action the field sends as its last
    /// letter goes is not its cancel.
    func testDeletingTheLastLetterThroughTheEditorKeepsTheKeyboard() throws {
        let (host, bar) = try strip(.always)
        defer { host.finish() }
        settle(host)
        let search = try XCTUnwrap(bar.search)
        search.part.button.performClick(nil)
        settle(host)
        let field = search.field
        let editor = try XCTUnwrap(field.currentEditor() as? NSTextView)
        editor.insertText("a", replacementRange: editor.selectedRange())
        settle(host)
        XCTAssertEqual(query.wrappedValue, "a")

        editor.selectAll(nil)
        editor.insertText("", replacementRange: editor.selectedRange())
        settle(host)
        XCTAssertEqual(query.wrappedValue, "")
        XCTAssertTrue(field.isEdited, "the last letter deleted keeps the keyboard")
        XCTAssertEqual(search.standing, .opened)
    }

    func testSearchUsesARegularFieldWithRoomAboveAndBelowInBothStrips() throws {
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                VStack {
                    Toolbar { SearchField(self.query.projectedValue).id("inline") }
                }
                .toolbar(.bottom) { SearchField(self.query.projectedValue).id("foot") }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        settle(host)
        let fields = host.nativeViews(AppKitBottomToolbar.self).compactMap { $0.search?.field }
        XCTAssertEqual(fields.count, 2)
        for field in fields {
            let room = try XCTUnwrap(field.superview).bounds
            XCTAssertEqual(field.controlSize, .regular)
            XCTAssertNotNil(field.fill)
            XCTAssertGreaterThanOrEqual(field.bounds.height, 28)
            XCTAssertGreaterThanOrEqual(field.frame.minY, 6)
            XCTAssertEqual(field.frame.minY, room.height - field.frame.maxY, accuracy: 1)
        }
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
        XCTAssertEqual(search.field.frame.union(search.close.frame).width, 180 - 2 * AppKitBottomToolbar.inset, accuracy: 0.5)
        XCTAssertLessThan(search.field.frame.maxX, search.close.frame.minX)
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

    func testAdjacentBottomBarsFollowTheTallerBarAsItsContentChanges() throws {
        let (query, searches) = (query, State(wrappedValue: true))
        let host = AppKitRuntime.running(reducesMotion: true) {
            SidebarView {
                Text("Folders").toolbar(.bottom) { Text("Status") }
            } detail: {
                Text("Notes").toolbar(.bottom) {
                    if searches.wrappedValue { SearchField(query.projectedValue) }
                    else { Button("Save") {} }
                }
            }
            .showsSidebar(State(wrappedValue: true).projectedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        for shows in [true, false] {
            searches.wrappedValue = shows
            settle(host)
            let bars = host.nativeViews(AppKitFootBar.self).filter { $0.showsAnything }
            XCTAssertEqual(bars.count, 2)
            let height = try XCTUnwrap(bars.map { $0.toolbar.preferredHeight }.max())
            for bar in bars { XCTAssertEqual(bar.toolbar.frame.height, height, accuracy: 0.5) }
        }
    }

    /// A SEARCH AT A SIDEBAR'S FOOT COMES BACK WITH ITS SIDEBAR: hidden, the sidebar hands it to the detail's foot; shown
    /// again it takes it back, and the detail's strip letting it go takes nothing from the one it stands on.
    func testASidebarsSearchComesBackWithItsSidebar() throws {
        let (query, shows) = (query, State(wrappedValue: true))
        let host = AppKitRuntime.running(reducesMotion: true) {
            SidebarView {
                Text("Folders").pageTitle("Folders").toolbar(.bottom) { SearchField(query.projectedValue).id("search") }
            } detail: {
                Text("Notes").pageTitle("Notes")
            }
            .showsSidebar(shows.projectedValue)
        }
        defer { host.finish() }
        let window = try XCTUnwrap(host.windowsForTesting.first?.window)
        window.setContentSize(NSSize(width: 1200, height: 800))
        settle(host)
        let split = try XCTUnwrap(host.nativeViews(AppKitSidebarView.self).first)
        let field = try XCTUnwrap(host.viewForTesting(id: .named("search")) as? AppKitSearchFieldView)
        XCTAssertTrue(split.isEffectivelyPresentedForTesting)
        XCTAssertTrue(field.superview is AppKitBottomToolbar, "at the sidebar's foot")

        split.toggleForTesting()
        for _ in 0..<3 { settle(host) }
        XCTAssertTrue(field.isDescendant(of: split.detailSurfaceForTesting), "the sidebar hidden, at the detail's")

        split.toggleForTesting()
        for _ in 0..<3 { settle(host) }
        XCTAssertTrue(field.superview is AppKitBottomToolbar, "shown again, at the sidebar's foot")
        XCTAssertFalse(field.isDescendant(of: split.detailSurfaceForTesting))
    }

    /// A SEARCH MOVED FROM THE TOP BAR TO THE FOOT FOLDS THERE AS ONE WRITTEN THERE: opened and left empty, it is its
    /// magnifier again, the strip's items back.
    func testASearchMovedToTheFootFoldsThere() throws {
        let (query, edge) = (query, State(wrappedValue: ToolbarEdge.top))
        let host = AppKitRuntime.running(reducesMotion: true) {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Root").pageTitle("Notes").toolbar(edge.wrappedValue) {
                    Button("Sort") {}.id("sort")
                    SearchField(query.projectedValue).collapses(.always).id("search")
                }
            } destination: { _ in Text("Pushed") }
        }
        defer { host.finish() }
        settle(host)
        edge.wrappedValue = .bottom
        settle(host)
        let strip = try XCTUnwrap(host.nativeViews(AppKitBottomToolbar.self).first)
        let search = try XCTUnwrap(strip.search)
        XCTAssertEqual(search.standing, .folded)
        search.part.button.performClick(nil)
        settle(host)
        XCTAssertEqual(search.standing, .opened)
        try XCTUnwrap(search.field.window).makeFirstResponder(nil)
        settle(host)
        XCTAssertEqual(search.standing, .folded, "empty, it folds")
        XCTAssertFalse(strip.runs.contains { $0.isHidden }, "the strip's items back")
    }

    /// A SEARCH ENABLED ONCE ITS STRIP STANDS IS OPENED BY ITS MAGNIFIER: the magnifier takes input as its search does, now.
    func testTheMagnifierTakesInputAsItsSearchDoesNow() throws {
        let (query, enabled) = (query, State(wrappedValue: false))
        let host = AppKitRuntime.running {
            VStack {
                Toolbar {
                    Button("Add") {}
                    SearchField(query.projectedValue).collapses(.always).isEnabled(enabled.wrappedValue).id("search")
                }
                .width(400)
            }
        }
        defer { host.finish() }
        settle(host)
        let search = try XCTUnwrap(host.nativeViews(AppKitBottomToolbar.self).first?.search)
        XCTAssertFalse(search.part.button.isEnabled)
        enabled.wrappedValue = true
        settle(host)
        XCTAssertTrue(search.part.button.isEnabled, "enabled since")
        XCTAssertTrue(search.field.isHidden, "folded still")
        search.part.button.performClick(nil)
        settle(host)
        XCTAssertEqual(search.standing, .opened)
    }

    /// AN ITEM COMING BESIDE THE SEARCH LEAVES IT THE KEYBOARD: only what changed of the bar is made again, whether the
    /// search stands by itself or was opened from its magnifier.
    func testAnItemComingBesideTheSearchLeavesItTheKeyboard() throws {
        for collapse in [SearchCollapse.automatic, .always] {
            let (query, finds) = (query, State(wrappedValue: false))
            let host = AppKitRuntime.running {
                NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                    Text("Root").pageTitle("Notes").toolbar {
                        if finds.wrappedValue { Button("Clear") {}.id("clear") }
                        SearchField(query.projectedValue).collapses(collapse).id("search")
                    }
                } destination: { _ in Text("Pushed") }
            }
            defer { host.finish() }
            settle(host)
            let bar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
            if collapse == .always { bar.performForTesting(AppKitWindowToolbar.searchButton) }
            settle(host)
            let item = { bar.itemForTesting(AppKitWindowToolbar.search) as? NSSearchToolbarItem }
            let field = try XCTUnwrap(item()?.searchField)
            XCTAssertTrue(try XCTUnwrap(field.window).makeFirstResponder(field))
            XCTAssertNotNil(field.currentEditor())

            finds.wrappedValue = true
            settle(host)
            XCTAssertNotNil(bar.itemForTesting(titled: "Clear"), "\(collapse)")
            XCTAssertTrue(item()?.searchField === field, "\(collapse): the search stands")
            XCTAssertNotNil(field.currentEditor(), "\(collapse): and keeps the keyboard")
        }
    }

    /// AN OPENING IS FORGOTTEN AS THE SEARCH STOPS COLLAPSING: asked to collapse again, empty, it is a magnifier again.
    @MainActor
    func testTheTopSearchForgetsAnOpeningInAutomaticMode() throws {
        let query = State(wrappedValue: "")
        let mode = State(wrappedValue: SearchCollapse.always)
        let host = AppKitRuntime.running {
            NavigationStack(State(wrappedValue: [Int]()).projectedValue) {
                Text("Notes").toolbar {
                    SearchField(query.projectedValue)
                        .collapses(mode.wrappedValue).id("search")
                }
            } destination: { _ in Text("Next") }
        }
        defer { host.finish() }
        settle(host)
        let bar = try XCTUnwrap(host.windowsForTesting.first).toolbarForTesting
        bar.performForTesting(AppKitWindowToolbar.searchButton)
        settle(host)
        let item = try XCTUnwrap(
            bar.itemForTesting(AppKitWindowToolbar.search)
                as? NSSearchToolbarItem)
        let window = try XCTUnwrap(item.searchField.window)
        XCTAssertTrue(window.makeFirstResponder(item.searchField))

        mode.wrappedValue = .automatic
        settle(host)
        window.makeFirstResponder(nil)
        settle(host)
        XCTAssertNil(item.searchField.currentEditor())

        mode.wrappedValue = .always
        settle(host)
        XCTAssertNotNil(bar.itemForTesting(AppKitWindowToolbar.searchButton),
                        "an opening before automatic mode survived")
    }
}
