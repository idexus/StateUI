// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIGTK
@testable import StateUIGTKDriver
import CStateUIGTK
import XCTest

/// What the library said, as a test hears it.
private final class Said: @unchecked Sendable {
    var complaints: [Complaint] = []
    var emptyViewports: [String] { complaints.filter { $0.code == .emptyViewport }.map(\.message) }
}

@MainActor
final class GTKItemsViewTests: XCTestCase {
    /// A list with entries that GTK lays out with no room says so once the host rests: one whose column was given none. A list given its
    /// height says nothing.
    func testAListLaidOutWithNoRoomIsSaidOnce() throws {
        onUIThread {
            let said = Said()
            Complaints.route(to: { said.complaints.append($0) })
            defer { Complaints.route(to: nil) }
            let host = GTKRuntime.running {
                VStack {
                    Text("Above")
                    VStack { ItemsView(0..<3) { Text("Folded \($0)") } }.height(0)
                    ItemsView(0..<4) { Text("Kept \($0)") }.height(160)
                }
                .width(305)
            }
            host.settle { !said.emptyViewports.isEmpty }
            XCTAssertEqual(said.emptyViewports.count, 1, "\(said.emptyViewports)")
            XCTAssertTrue(said.emptyViewports.contains { $0.contains("3 entries") }, "the list its column gave nought")
            XCTAssertFalse(said.emptyViewports.contains { $0.contains("4 entries") }, "the list given its height")
        }
    }

    /// A row stands as tall as its entry, so only the rows its view holds are shown: at their least, a StateUI
    /// panel's nothing, every row GTK binds would stand in view at once. The entry is measured beside the list, as
    /// the machine's font sets its words.
    func testARowStandsAsTallAsItsEntry() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    Text("Item 0").padding(12)
                    ItemsView(0..<100) { Text("Item \($0)").padding(12) }.width(300).height(300)
                }
            }
            let entry = try XCTUnwrap(host.views(GTKTextView.self).first)
            let list = try XCTUnwrap(host.views(GTKItemsView.self).first)
            host.settle { entry.frame.height > 0 && list.shownRows.contains(Int32(entry.frame.height)) }
            let (tall, rows) = (entry.frame.height, list.shownRows)

            XCTAssertEqual(Set(rows), [Int32(tall)], "each as tall as its entry")
            XCTAssertEqual(rows.count, Int((300 / tall).rounded(.up)), "as many as 300 holds, the last cut short")
        }
    }

    /// An item laid out already glides to where its alignment stands it, unless the user asks for less motion; one
    /// further off is brought into view at once, as GTK lays its rows out only as it comes to them.
    func testAnItemLaidOutGlidesToItsPlace() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                ItemsView(0..<100) { Text("Item \($0)").padding(12) }.width(300).height(300)
            }
            let list = try XCTUnwrap(host.views(GTKItemsView.self).first)
            host.settle { list.shownRows.count > 4 }
            let row = Double(try XCTUnwrap(list.shownRows.first))
            let ids = list.holders.entries.sections.flatMap(\.items)
            XCTAssertEqual(ids.count, 100)
            guard ids.count == 100 else { return }

            list.scroll(to: ids[3], alignment: .start, answering: nil)
            XCTAssertEqual(list.glidesForTesting, !host.runtime.reducesMotion(), "laid out: it glides")
            host.settle { !list.glidesForTesting && abs(list.offsetForTesting - 3 * row) < 0.5 }
            XCTAssertEqual(list.offsetForTesting, 3 * row, accuracy: 0.5, "row 3 at the start")

            list.scroll(to: ids[90], alignment: .start, answering: nil)
            XCTAssertFalse(list.glidesForTesting, "too far to be laid out: brought into view at once")
        }
    }

    /// A DEPTH A LIST KEEPS CLEAR IS NO RULE OF ITS OWN: a foot growing a point at a time over it writes the list's one
    /// rule again, never one for each depth.
    func testAFootGrowingOverAListAddsNoRuleADepth() throws {
        try onUIThread {
            let tall = State(wrappedValue: 40.0)
            let host = GTKRuntime.running(reducesMotion: true) {
                VStack {
                    Grid { ItemsView(0..<40) { Text("Item \($0)") } }
                        .ignoresSafeArea(.bottom)
                        .safeAreaInset(edge: .bottom) { Rectangle().fill(.blue).height(tall.wrappedValue) }
                        .width(300).height(300)
                }
            }
            let list = try XCTUnwrap(host.views(GTKItemsView.self).first)
            host.settle { list.shownRows.count > 1 }
            let rules = GTKStyleSheet.ruleCount
            for depth in 41...60 {
                tall.wrappedValue = Double(depth)
                host.step()
            }
            XCTAssertLessThanOrEqual(GTKStyleSheet.ruleCount, rules + 1, "a rule for each depth on the way")
        }
    }
}

extension GTKItemsViewTests {
    /// A collection paints nothing behind its rows of its own, a list and a grid alike: what stands under it shows.
    func testACollectionShowsWhatStandsUnderIt() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack {
                    ItemsView(0..<1) { Text("Item \($0)").padding(12) }.width(300).height(200)
                    ItemsView(0..<1) { Text("Tile \($0)").padding(12) }.layout(.grid(minimumItemWidth: 100)).width(300).height(200)
                }
            }
            let collections = host.views(GTKItemsView.self)
            host.settle { collections.allSatisfy { $0.shownRows.count == 1 } }

            for collection in collections {
                let pixel = try XCTUnwrap(collection.pixels(at: [(150, 190)]).first)
                XCTAssertEqual(pixel >> 24, 0, "nothing painted beneath the rows: \(String(pixel, radix: 16))")
            }
        }
    }

    /// The item selected is shaded in the color of the words around it, a list's row and a grid's tile alike: no hue
    /// of its own beside the page it stands on.
    func testTheSelectedItemIsShadedInItsWordsColor() throws {
        try onUIThread {
            let (row, tile) = (State<Int?>(wrappedValue: 1), State<Int?>(wrappedValue: 1))
            let host = GTKRuntime.running {
                VStack {
                    ItemsView(0..<3) { Text("Item \($0)").padding(12) }.selection(row.projectedValue)
                        .width(300).height(200)
                    ItemsView(0..<3) { Text("Tile \($0)").padding(12) }.selection(tile.projectedValue)
                        .layout(.grid(minimumItemWidth: 100)).width(300).height(200)
                }
            }
            let collections = host.views(GTKItemsView.self)
            host.settle { collections.allSatisfy { $0.shownRows.count == 3 } }

            for (collection, point) in zip(collections, [(150.0, 69.0), (150.0, 24.0)]) {
                let pixel = try XCTUnwrap(collection.pixels(at: [point]).first)
                let (red, green, blue) = (pixel >> 16 & 0xFF, pixel >> 8 & 0xFF, pixel & 0xFF)
                XCTAssertGreaterThan(pixel >> 24, 0, "shaded: \(String(pixel, radix: 16))")
                XCTAssertTrue(red == green && green == blue, "in the words' color: \(String(pixel, radix: 16))")
            }
        }
    }

    /// A row is named by what its entry says (`MountedElement.spokenWords`): the screen reader reads a row by its
    /// name alone.
    func testARowIsNamedByWhatItsEntrySays() throws {
        try onUIThread {
            let host = GTKRuntime.running {
                VStack { ItemsView(0..<3) { Text("Item \($0)").padding(12) }.width(300).height(300) }
            }
            let list = try XCTUnwrap(host.views(GTKItemsView.self).first)
            let names = {
                list.made.compactMap { row, cell in
                    cell.identity.map { _ in gtk_list_item_get_accessible_label(row).map { String(cString: $0) } ?? "" }
                }.sorted()
            }
            host.settle { names() == ["Item 0", "Item 1", "Item 2"] }

            XCTAssertEqual(names(), ["Item 0", "Item 1", "Item 2"])
        }
    }
}

private extension GTKItemsView {
    /// The heights of the rows GTK shows, in order.
    var shownRows: [Int32] {
        var scrolled = gtk_widget_get_first_child(widget)
        while let each = scrolled, g_type_check_instance_is_a(each.of(GTypeInstance.self), gtk_scrolled_window_get_type()) == 0 {
            scrolled = gtk_widget_get_first_child(each)
        }
        guard let scrolled, let list = gtk_scrolled_window_get_child(scrolled.opaque) else { return [] }
        var rows: [Int32] = []
        var row = gtk_widget_get_first_child(list)
        while let each = row {
            if gtk_widget_get_mapped(each) != 0 { rows.append(gtk_widget_get_height(each)) }
            row = gtk_widget_get_next_sibling(each)
        }
        return rows
    }
}
