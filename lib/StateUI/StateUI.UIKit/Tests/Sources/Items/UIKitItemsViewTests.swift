// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import UIKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@testable import StateUIUIKit
import XCTest

/// Three items, the first selected.
private struct ChoosingPage: View {
    @State private var selected: Int? = 0

    var body: some View {
        ItemsView(0..<3) { Text("Item \($0)").padding(12) }
            .selection($selected)
            .width(300).height(400)
    }
}

/// Mail whose items offer their actions in a context menu, each action written into `done`.
private struct MailPage: View {
    @State private var done: [String] = []

    var body: some View {
        VStack {
            Text(done.joined(separator: " ")).id("done")
            ItemsView(["mail"]) { item in
                Text(item).padding(12).contextMenu {
                    Button("Archive") { done.append("archived") }
                    Separator()
                    Button("Delete") { done.append("deleted") }.role(.destructive)
                }
            }
            .width(300).height(400)
        }
    }
}

/// A list selecting many above one selecting one.
private struct ManyAndOnePage: View {
    @State private var many: Set<String> = []
    @State private var one: String?

    var body: some View {
        VStack {
            ItemsView(["a", "b"]) { Text($0).padding(12) }.selection($many).width(300).height(200)
            ItemsView(["a", "b"]) { Text($0).padding(12) }.selection($one).width(300).height(200)
        }
    }
}

/// A hundred rows, scrolled to their last as the list is made.
private struct OpeningAtTheEnd: View {
    @State private var list = Control<ItemsView<Int>>()

    var body: some View {
        ItemsView(0..<100) { Text("Row \($0)").font(.size(14)).padding(10) }
            .control(list)
            .onCreated { try await list.scroll(to: 99, alignment: .end) }
            .width(300).height(400)
    }
}

/// What the library said, as a test hears it.
private final class Said: @unchecked Sendable {
    var complaints: [Complaint] = []
    var emptyViewports: [String] { complaints.filter { $0.code == .emptyViewport }.map(\.message) }
}

@MainActor
final class UIKitItemsViewTests: XCTestCase {
    /// AN ITEM STANDS AT THE SIZE IT ASKED FOR LAST, HOWEVER OFTEN IT ASKED BEFORE THE DISPLAY'S COMMIT: UIKit hears a
    /// collection's cells twice before one and lets the rest fall, so an item opened in the line after a scroll to it
    /// kept the height it had until it changed again.
    func testAnItemStandsAtItsLastSizeHoweverOftenItAsked() throws {
        for layout in [ItemsLayout.list(), .row(), .grid(minimumItemWidth: 90)] {
            let long = State(wrappedValue: 44.0)
            let host = UIKitRuntime.running(reducesMotion: true) {
                let length = long.wrappedValue
                return ItemsView(0..<30) { Text("Item \($0)").width(length).height(length) }.layout(layout).width(300).height(220)
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
            func first() -> Double? {
                items.collection.cellForItem(at: IndexPath(item: 0, section: 0)).map {
                    layout.isAcross ? Double($0.frame.width) : Double($0.frame.height)
                }
            }
            host.settle { first() == 44 }
            XCTAssertEqual(first(), 44, "as made, \(layout)")

            for length in [50.0, 60, 70, 80] {
                long.wrappedValue = length
                host.runtime.pump.turn()
                items.collection.layoutIfNeeded()
            }
            host.settle { first() == 80 }
            XCTAssertEqual(first(), 80, "the last of four before one commit, \(layout)")
        }
    }

    /// The same of a list whose first cells were held in no window, as a sidebar's are before the user shows it.
    func testAListLaidOutBeforeItsWindowKeepsItsItemsLastSize() throws {
        let shown = State(wrappedValue: false), tall = State(wrappedValue: 44.0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            let height = tall.wrappedValue
            return SidebarView {
                ItemsView(0..<30) { Text("Item \($0)").height(height) }
            } detail: {
                Text("Detail")
            }
            .showsSidebar(shown.projectedValue)
        }
        defer { host.finish() }
        func list() -> UICollectionView? { host.views(UIKitItemsView.self).first?.collection }
        func first() -> Double? {
            list()?.cellForItem(at: IndexPath(item: 0, section: 0)).map { Double($0.frame.height) }
        }
        // A phone's sidebar is made in no window; an iPad's may stand in one, hidden.
        if UIDevice.current.userInterfaceIdiom == .phone {
            XCTAssertNil(try XCTUnwrap(list()).window, "made, not shown yet")
        }
        shown.wrappedValue = true
        host.settle { list()?.window != nil && first() == 44 }
        XCTAssertEqual(first(), 44, "as made")

        for height in [50.0, 60, 70, 80] {
            tall.wrappedValue = height
            host.runtime.pump.turn()
            list()?.layoutIfNeeded()
        }
        host.settle { first() == 80 }
        XCTAssertEqual(first(), 80, "the last of four before one commit")
    }

    func testOnlySingleSelectionFollowsKeyboardFocusWhenTheModeChanges() throws {
        let mode = State(wrappedValue: SelectionMode.single)
        let one = State<Int?>(wrappedValue: nil)
        let many = State<Set<Int>>(wrappedValue: [])
        let host = UIKitRuntime.running({
            let list = ItemsView(0..<3) { Text("Item \($0)") }
            let selecting = mode.wrappedValue == .single ? list.selection(one.projectedValue)
                : mode.wrappedValue == .multiple ? list.selection(many.projectedValue) : list
            selecting.width(300).height(200)
        })
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        for selection in [SelectionMode.single, .multiple, .single, .none, .single] {
            mode.wrappedValue = selection
            host.settle { list.modeForTesting == selection }
            XCTAssertEqual(list.modeForTesting, selection)
            XCTAssertEqual(list.collection.allowsFocus, selection == .single)
            XCTAssertEqual(list.collection.selectionFollowsFocus, selection == .single)
        }
    }

    /// A list the user scrolled keeps its rows as its sides turn, their measured heights gone with the layout; one at its
    /// end stays with its last row, its foot turning with its sides as a phone lies down.
    func testAListTheUserScrolledKeepsItsRowsAsItsSidesTurn() throws {
        for atItsEnd in [false, true] {
            let host = UIKitRuntime.running(reducesMotion: true) {
                ItemsView(Array(0..<60)) { Text("Row \($0)").height(80) }
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
            let list = items.collection
            for step in 1...(atItsEnd ? 80 : 30) {
                let end = max(0, list.contentSize.height - list.bounds.height)
                list.contentOffset.y = min(end, Double(step) * 80)
                list.layoutIfNeeded()
            }
            let shown = { (y: Double) in
                list.indexPathForItem(at: CGPoint(x: list.bounds.midX, y: list.contentOffset.y + y))?.item
            }
            let foot = list.bounds.height - 1
            let before = try XCTUnwrap(atItsEnd ? shown(foot) : shown(1))
            items.applyClearance(Clearance(top: 0, left: 90, bottom: atItsEnd ? 30 : 0, right: 0))
            list.layoutIfNeeded()
            host.settle { shown(atItsEnd ? foot - 30 : 1) == before }
            XCTAssertEqual(shown(atItsEnd ? foot - 30 : 1), before, atItsEnd ? "at its end" : "in its middle")
        }
    }

    /// A list at its start stays at its start as its sides turn, its header taller or shorter in the room left.
    func testAListAtItsStartStaysThereAsItsHeaderTurns() throws {
        let words = Array(repeating: "A header long enough to break", count: 8).joined(separator: " ")
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(Array(0..<60)) { Text("Row \($0)").height(80) }.header { Text(words) }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let list = items.collection
        items.applyClearance(Clearance(top: 0, left: 0, bottom: 0, right: 0))
        host.settle { !list.visibleCells.isEmpty }
        for left in [150.0, 0] {
            items.applyClearance(Clearance(top: 0, left: left, bottom: 0, right: 0))
            list.layoutIfNeeded()
            XCTAssertEqual(list.contentOffset.y, 0, accuracy: 0.5, "beside \(left)")
        }
    }

    /// Scrolls `list` down to its end, which moves away as the items on the way are measured, and never past it.
    private static func scrollToTheEnd(of list: UICollectionView) {
        for _ in 0..<500 {
            let end = list.contentSize.height - list.bounds.height
            guard end - list.contentOffset.y > 0.5 else { break }
            list.contentOffset.y = min(list.contentOffset.y + 80, end)
            list.layoutIfNeeded()
        }
    }

    /// `count` rows of 80, a footer after them where `footed`.
    private static func rows(_ count: Int, footed: Bool) -> ItemsView<Int> {
        let rows = ItemsView(Array(0..<count)) { Text("Row \($0)").height(80) }
        return footed ? rows.footer { Text("Loading more") } : rows
    }

    /// A list at its end stays there though a footer ends it, and one near its end stands no further than it reaches.
    func testAListStandsWithinItsReachAsItsSidesTurn() throws {
        for footed in [true, false] {
            let host = UIKitRuntime.running(reducesMotion: true) {
                footed ? Self.rows(60, footed: true) : Self.rows(60, footed: false).layout(.grid(minimumItemWidth: 120, spacing: 0))
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
            let list = items.collection
            let end = { max(0, list.contentSize.height - list.bounds.height) }
            items.applyClearance(Clearance(top: 0, left: footed ? 0 : 90, bottom: 0, right: 0))
            for step in 1...80 {
                list.contentOffset.y = min(max(0, end() - (footed ? 0 : 100)), Double(step) * 80)
                list.layoutIfNeeded()
            }
            items.applyClearance(Clearance(top: 0, left: footed ? 90 : 0, bottom: 0, right: 0))
            list.layoutIfNeeded()
            XCTAssertLessThanOrEqual(list.contentOffset.y, end() + 1, "past its end, footed \(footed)")
            if footed { XCTAssertEqual(list.contentOffset.y, end(), accuracy: 1, "at its end") }
        }
    }

    /// A list the user scrolled keeps its rows as it gains a footer and loses it, its layout made anew each time - and so does
    /// one whose entries come in the same change.
    func testAListTheUserScrolledKeepsItsRowsAsAFooterComesAndGoes() throws {
        let (loading, count) = (State(wrappedValue: false), State(wrappedValue: 60))
        let host = UIKitRuntime.running(reducesMotion: true) {
            Self.rows(count.wrappedValue, footed: loading.wrappedValue)
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
        host.settle { !list.visibleCells.isEmpty }
        for step in 1...30 {
            list.contentOffset.y = Double(step) * 80
            list.layoutIfNeeded()
        }
        let top = { list.indexPathForItem(at: CGPoint(x: list.bounds.midX, y: list.contentOffset.y + 1))?.item }
        let before = try XCTUnwrap(top())
        for (footed, rows) in [(true, 60), (false, 80)] {
            (loading.wrappedValue, count.wrappedValue) = (footed, rows)
            host.runtime.pump.turn()
            for _ in 0..<3 { host.frame() }
            list.layoutIfNeeded()
            XCTAssertEqual(top(), before, "footed \(footed), \(rows) rows")
        }
    }

    /// The end told once is told no second time as the list's sides turn there.
    func testTheEndIsToldOnceThoughTheSidesTurnThere() throws {
        let reached = State(wrappedValue: 0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            Self.rows(60, footed: false).onEndReached { reached.wrappedValue += 1 }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        items.applyClearance(Clearance(top: 0, left: 0, bottom: 0, right: 0))
        Self.scrollToTheEnd(of: items.collection)
        host.settle { host.frame(); return reached.wrappedValue > 0 }
        XCTAssertEqual(reached.wrappedValue, 1, "its end")

        for left in [90.0, 0] {
            items.applyClearance(Clearance(top: 0, left: left, bottom: 0, right: 0))
            for _ in 0..<10 {
                RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
                host.runtime.pump.turn()
                host.layOut()
                host.frame()
            }
            XCTAssertEqual(reached.wrappedValue, 1, "still there, beside \(left)")
        }
    }

    /// The end is not reached by a layout guessing at it as the program turns a grid into a list, by many rows short of it or by
    /// one, though its items are taken for lower ones until they are measured.
    func testNoEndIsReachedAsAGridTurnsIntoAList() throws {
        for (tall, high, row) in [(200.0, 400.0, 12), (200, 400, 16), (400, 400, 17), (700, 700, 17)] {
            let isGrid = State(wrappedValue: true), reached = State(wrappedValue: 0)
            let host = UIKitRuntime.running(reducesMotion: true) {
                let grid = isGrid.wrappedValue
                return ItemsView(Array(0..<60)) { Text("Item \($0)").height(tall) }
                    .layout(grid ? .grid(minimumItemWidth: 90, spacing: 0) : .list())
                    .onEndReached { reached.wrappedValue += 1 }
                    .width(300).height(high)
            }
            defer { host.finish() }
            let list = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
            host.settle { !list.visibleCells.isEmpty }
            for step in 1...row {
                list.contentOffset.y = Double(step) * tall + 50
                list.layoutIfNeeded()
            }
            for _ in 0..<3 { host.frame() }
            XCTAssertEqual(reached.wrappedValue, 0, "at row \(row) of twenty, the last out of sight")

            isGrid.wrappedValue = false
            host.runtime.pump.turn()
            // A frame lays nothing out where no view's frame is read: it is a list once its cells are as wide as it.
            let isList = { !list.visibleCells.isEmpty && list.visibleCells.allSatisfy { $0.frame.width == 300 } }
            host.settle(until: isList)
            XCTAssertTrue(isList(), "at row \(row), a list now")
            for _ in 0..<5 { host.frame() }
            XCTAssertEqual(reached.wrappedValue, 0, "at row \(row) of \(tall), its end only guessed at")

            Self.scrollToTheEnd(of: list)
            host.settle { host.frame(); return reached.wrappedValue > 0 }
            XCTAssertEqual(reached.wrappedValue, 1, "its end, once it is there")
        }
    }

    /// The same as the list grows narrower alone, no side of it turning.
    func testNoEndIsReachedAsAListGrowsNarrower() throws {
        let width = State(wrappedValue: 300.0), reached = State(wrappedValue: 0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            let wide = width.wrappedValue
            return Self.rows(60, footed: false).onEndReached { reached.wrappedValue += 1 }.width(wide).height(400)
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
        host.settle { !list.visibleCells.isEmpty }
        // Two rows and a half short of its end: 60 rows of 80, 400 of them in sight.
        for offset in stride(from: 80.0, to: 4_200, by: 80) + [4_200] {
            list.contentOffset.y = offset
            list.layoutIfNeeded()
        }
        for _ in 0..<3 { host.frame() }
        XCTAssertEqual(reached.wrappedValue, 0, "short of its end")
        width.wrappedValue = 200
        host.runtime.pump.turn()
        let isNarrower = { list.bounds.width == 200 && list.visibleCells.allSatisfy { $0.frame.width == 200 } }
        host.settle(until: isNarrower)
        XCTAssertTrue(isNarrower(), "narrower now")
        for _ in 0..<5 { host.frame() }
        XCTAssertEqual(reached.wrappedValue, 0, "its end only guessed at")
        XCTAssertEqual(list.contentOffset.y, 4_200, accuracy: 1, "where it stood")
    }

    /// A LIST STANDS WHERE THE PROGRAM PUT IT, UIKIT'S OWN SETTLING UNDER WAY OR NOT: rows lower than their estimate shorten the
    /// list, and UIKit takes it back by as much over some frames - from wherever it stands then. A bar growing meanwhile found
    /// the last row under it.
    func testAListAtItsEndStaysThereAsItsRowsAreMeasured() throws {
        for wait in [0, 2, 5] {
            let host = UIKitRuntime.running(reducesMotion: true) {
                VStack {
                    Text("Rows")
                    ItemsView(0..<60) { Text("Row \($0)").height(30) }.width(300).height(500)
                }
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
            let list = items.collection
            host.settle { list.visibleCells.count > 5 }
            items.scroll(to: try XCTUnwrap(items.holders.entries.sections.first?.items.last), alignment: .end, answering: nil)
            for _ in 0..<20 {
                guard items.holders.scrollTarget != nil else { break }
                RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002))
                host.runtime.pump.turn()
                host.layOut()
            }
            XCTAssertNil(items.holders.scrollTarget, "it stands")
            for _ in 0..<wait { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.008)) }

            items.keepClear(Clearance(top: 0, left: 0, bottom: 60, right: 0))
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
            let last = try XCTUnwrap(list.layoutAttributesForItem(at: IndexPath(item: 59, section: 0))).frame.maxY
            XCTAssertEqual(last - list.contentOffset.y, 440, accuracy: 1, "clear of the bar, grown after \(wait) steps")
        }
    }

    /// The end is not reached by a layout guessing at it: a list short of its end, by many rows or by two, tells none as its
    /// sides turn, though the layout made anew takes each row for a lower one until it is measured.
    func testNoEndIsReachedAsAListsSidesTurn() throws {
        for short in [20.0, 2.5] {
            let reached = State(wrappedValue: 0)
            let host = UIKitRuntime.running(reducesMotion: true) {
                Self.rows(60, footed: false).onEndReached { reached.wrappedValue += 1 }
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
            let list = items.collection
            items.applyClearance(Clearance(top: 0, left: 0, bottom: 0, right: 0))
            /// Walks the list down until `rows` of it are left below.
            func walk(short rows: Double) {
                let stands = (60 - rows) * 80 - Double(list.bounds.height)
                for offset in stride(from: Double(list.contentOffset.y), to: stands, by: 80) + [stands] {
                    list.contentOffset.y = offset
                    list.layoutIfNeeded()
                }
            }
            walk(short: short)
            for _ in 0..<3 { host.frame() }
            XCTAssertEqual(reached.wrappedValue, 0, "\(short) rows short of its end")
            items.applyClearance(Clearance(top: 0, left: 90, bottom: 0, right: 0))
            for _ in 0..<5 { host.frame() }
            XCTAssertEqual(reached.wrappedValue, 0, "\(short) rows short, its end only guessed at")

            Self.scrollToTheEnd(of: list)
            host.settle { host.frame(); return reached.wrappedValue > 0 }
            XCTAssertEqual(reached.wrappedValue, 1, "its end, once it is there")
        }
    }

    /// A list with entries that UIKit lays out with no room says so once the host rests: one in a column with no height of its own, one whose column was given none. A list given its
    /// height says nothing.
    func testAListLaidOutWithNoRoomIsSaidOnce() throws {
        let said = Said()
        Complaints.route(to: { said.complaints.append($0) })
        defer { Complaints.route(to: nil) }
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                Text("Above")
                ItemsView(0..<5) { Text("Natural \($0)") }
                VStack { ItemsView(0..<3) { Text("Folded \($0)") } }.height(0)
                ItemsView(0..<4) { Text("Kept \($0)") }.height(160)
            }
            .width(302)
        }
        defer { host.finish() }
        host.settle { host.frame(); return said.emptyViewports.count >= 2 }
        for _ in 0..<10 { host.frame() }
        XCTAssertEqual(said.emptyViewports.count, 2, "\(said.emptyViewports)")
        XCTAssertTrue(said.emptyViewports.contains { $0.contains("5 entries") }, "the list in a column")
        XCTAssertTrue(said.emptyViewports.contains { $0.contains("3 entries") }, "the list its column gave nought")
        XCTAssertFalse(said.emptyViewports.contains { $0.contains("4 entries") }, "the list given its height")
    }

    /// The first visible record keeps its measured partial offset once the new cells have laid out.
    @MainActor
    func testPrependingKeepsTheVisibleIDAndPartialOffset() throws {
        let data = State(wrappedValue: Array(50..<130))
        var reports: [[Int]] = []
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(data.wrappedValue) { id in
                Text("Record \(id)").height(40)
            }.height(120).width(300)
                .onVisibleItemsChanged { reports.append($0) }
                .preservesScrollPosition(true)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let collection = items.collection
        func measuredRow(_ item: Int) -> CGRect? {
            host.layOut()
            host.frame()
            let path = IndexPath(item: item, section: 0)
            guard let cell = collection.cellForItem(at: path) as? UIKitItemCell,
                  cell.holder.shown != nil, !cell.holder.needsItemLayout,
                  let frame = collection.layoutAttributesForItem(at: path)?.frame,
                  frame.height > 0, cell.frame == frame, frame.intersects(collection.bounds)
            else { return nil }
            return frame.offsetBy(dx: 0, dy: -collection.bounds.minY)
        }
        // UIKit counts the rows it makes ahead among the visible, out of sight as they are.
        func visibleRecords(startingAt firstID: Int) -> [Int] {
            collection.indexPathsForVisibleItems.filter { path in
                guard let cell = collection.cellForItem(at: path) else { return false }
                return !cell.isHidden && cell.frame.intersects(collection.bounds)
            }.map { firstID + $0.item }.sorted()
        }
        host.settle { measuredRow(0) != nil && reports.last?.first == 50 }
        let first = try XCTUnwrap(measuredRow(0))
        XCTAssertEqual(reports.last?.first, 50)
        let inset = (first.height / 2).rounded()
        collection.contentOffset.y += inset
        host.settle {
            guard let row = measuredRow(0) else { return false }
            return abs(row.minY - (first.minY - inset)) <= 1 && reports.last == visibleRecords(startingAt: 50)
        }
        let offset = try XCTUnwrap(measuredRow(0)).minY
        XCTAssertEqual(offset, first.minY - inset, accuracy: 1)
        XCTAssertLessThan(offset, 0)
        XCTAssertGreaterThan(offset, -first.height)
        let original = try XCTUnwrap(reports.last)
        XCTAssertEqual(original.first, 50)
        XCTAssertEqual(original, visibleRecords(startingAt: 50))
        data.wrappedValue = Array(0..<130)
        host.settle {
            guard let row = measuredRow(50), collection.numberOfItems(inSection: 0) == 130 else { return false }
            return abs(row.minY - offset) <= 1 && visibleRecords(startingAt: 0) == original && reports.last == original
        }
        XCTAssertEqual(visibleRecords(startingAt: 0), original)
        XCTAssertEqual(reports.last, original)
        XCTAssertEqual(try XCTUnwrap(measuredRow(50)).minY, offset, accuracy: 1)
    }

    /// A CELL UIKIT MAKES AHEAD IS NO ROW IN SIGHT: hidden, at the place and size it was made with, it stands nowhere in its
    /// list, so the end waits for no measure of it and no place is read of it.
    func testACellMadeAheadStandsNowhereInItsList() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(0..<30) { Text("Item \($0)").padding(12) }.width(300).height(300)
        }
        defer { host.finish() }
        let collection = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
        host.settle { !collection.visibleCells.isEmpty }
        let cell = try XCTUnwrap(collection.visibleCells.first as? UIKitItemCell)
        XCTAssertTrue(cell.holder.standsInItsList)

        cell.isHidden = true
        XCTAssertFalse(cell.holder.standsInItsList)
    }

    /// THE PROGRAM'S ITEM STANDS WHERE IT WAS PUT though the rows before it come out taller than they were taken for, as UIKit
    /// finds measuring ahead of the list's sight in its own time.
    func testTheProgramsItemStandsAgainAsTheRowsBeforeItGrow() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(0..<100) { Text("Item \($0)").height(40) }.width(300).height(300)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { !items.collection.visibleCells.isEmpty }
        var grown = 0.0
        let layout = UICollectionViewCompositionalLayout { _, _ in
            let row = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .absolute(40))
            let section = NSCollectionLayoutSection(group: .vertical(layoutSize: row, subitems: [NSCollectionLayoutItem(layoutSize: row)]))
            section.contentInsets.top = grown
            return section
        }
        items.collection.setCollectionViewLayout(layout, animated: false)
        items.scroll(to: try XCTUnwrap(items.holders.entries.sections.first?.items[50]), alignment: .start, answering: nil)
        host.settle { items.collection.contentOffset.y > 0 && items.holders.scrollTarget == nil }
        func off() throws -> Double {
            let row = items.collection.layoutAttributesForItem(at: IndexPath(item: 50, section: 0))
            return try XCTUnwrap(row).frame.minY - items.collection.contentOffset.y
        }
        XCTAssertEqual(try off(), 0, accuracy: 0.5)

        grown = 14
        layout.invalidateLayout()
        items.collection.layoutIfNeeded()
        XCTAssertEqual(try off(), 0, accuracy: 0.5, "the item stands off its place by what the rows before it grew")
    }

    /// THE ROW KEPT AS RECORDS COME BEFORE IT STANDS WHERE IT STOOD though the rows before it come out taller than they were taken
    /// for once it stands, as UIKit finds measuring ahead of the list's sight; a list moved since is left where it went.
    func testTheKeptRowStandsAgainAsTheRowsBeforeItGrow() throws {
        let kept = try KeptRow()
        defer { kept.host.finish() }
        kept.records.wrappedValue = Array(0..<130)
        kept.host.settle { kept.collection.contentOffset.y == 2017 }
        for _ in 0..<5 { kept.host.frame() }
        XCTAssertEqual(try kept.off(), -17, accuracy: 0.5)

        kept.grow(120)
        XCTAssertEqual(try kept.off(), -17, accuracy: 0.5, "the kept row stands off its place by what the rows before it grew")
        for _ in 0..<5 { kept.host.frame() }
        XCTAssertEqual(kept.shown, [50, 51, 52, 53])

        kept.collection.contentOffset.y = 400
        kept.grow(-120)
        XCTAssertEqual(kept.collection.contentOffset.y, 400, "a list moved since is left where it went")
    }

    /// THE KEPT ROW IS HELD FROM THE FIRST MOVE TO IT: the rows before it growing after each move, more times than the host
    /// layer moves the list, it comes to stand where it stood.
    func testTheKeptRowIsHeldFromTheFirstMoveToIt() throws {
        let kept = try KeptRow()
        defer { kept.host.finish() }
        kept.records.wrappedValue = Array(0..<130)
        var (stood, times) = (kept.collection.contentOffset.y, 0)
        for _ in 0..<200 {
            guard times < 6 else { break }
            kept.host.frame()
            guard kept.collection.contentOffset.y != stood else { continue }
            kept.grow(120)
            (stood, times) = (kept.collection.contentOffset.y, times + 1)
        }
        XCTAssertGreaterThan(times, 1, "the list moved to the row, and the rows before it grew")
        for _ in 0..<10 { kept.host.frame() }
        XCTAssertEqual(try kept.off(), -17, accuracy: 0.5, "the row was given up as the rows before it grew")
        XCTAssertEqual(kept.shown, [50, 51, 52, 53])
    }

    /// A list keeping its place, its row 50 seventeen points past its start, over a layout whose first row stands as far down as
    /// the test says.
    @MainActor
    private final class KeptRow {
        let host: UIKitRuntime
        let collection: UICollectionView
        let records = State(wrappedValue: Array(50..<130))
        private final class Told { var rows: [Int] = [] }
        private let told: Told
        var shown: [Int] { told.rows }
        private var layout: UICollectionViewCompositionalLayout!
        private var grown = 0.0

        init(preserving: State<Bool> = State(wrappedValue: true)) throws {
            let told = Told()
            let records = records
            host = UIKitRuntime.running(reducesMotion: true) {
                ItemsView(records.wrappedValue) { Text("Record \($0)").height(40) }.width(300).height(120)
                    .onVisibleItemsChanged { told.rows = $0 }
                    .preservesScrollPosition(preserving.wrappedValue)
            }
            collection = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
            self.told = told
            layout = UICollectionViewCompositionalLayout { [unowned self] _, _ in
                let row = NSCollectionLayoutSize(widthDimension: .fractionalWidth(1), heightDimension: .absolute(40))
                let rows = NSCollectionLayoutGroup.vertical(layoutSize: row, subitems: [NSCollectionLayoutItem(layoutSize: row)])
                let section = NSCollectionLayoutSection(group: rows)
                section.contentInsets.top = grown
                return section
            }
            collection.setCollectionViewLayout(layout, animated: false)
            host.settle { told.rows.first == 50 }
            collection.contentOffset.y = 17
            host.settle { told.rows == [50, 51, 52, 53] }
        }

        /// The rows before the list's first come out `points` taller, all told.
        func grow(_ points: Double) {
            grown += points
            layout.invalidateLayout()
            collection.layoutIfNeeded()
        }

        /// How far past the list's start row 50 begins, records before it.
        func off() throws -> Double {
            let row = collection.layoutAttributesForItem(at: IndexPath(item: 50, section: 0))
            return try XCTUnwrap(row).frame.minY - collection.contentOffset.y
        }
    }

    /// THE PROGRAM'S ITEM STAYS WHERE IT WAS PUT as the list lays itself out again, and a list moved since - a tap on the status
    /// bar, the keyboard's focus - is left where it went.
    func testTheProgramsItemStandsAgainOnlyWhereNothingMovedTheList() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(0..<100) { Text("Item \($0)").height(40) }.width(300).height(300)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { !items.collection.visibleCells.isEmpty }
        items.scroll(to: try XCTUnwrap(items.holders.entries.sections.first?.items[50]), alignment: .start, answering: nil)
        host.settle { items.collection.contentOffset.y > 0 && items.holders.scrollTarget == nil }
        let stood = items.collection.contentOffset.y

        items.collection.setNeedsLayout()
        items.collection.layoutIfNeeded()
        XCTAssertEqual(items.collection.contentOffset.y, stood)

        items.collection.contentOffset.y = 0
        items.collection.setNeedsLayout()
        items.collection.layoutIfNeeded()
        XCTAssertEqual(items.collection.contentOffset.y, 0, "another moved it")
    }

    /// A tap extends a selection of many - UIKit performs no primary action there, which would select the item alone -
    /// and opens an item of a list selecting one, as every host's tap does (`ItemsTap`).
    @MainActor
    func testATapExtendsASelectionOfManyAndOpensAnItemElsewhere() throws {
        let host = UIKitRuntime.running { ManyAndOnePage() }
        defer { host.finish() }
        let lists = host.views(UIKitItemsView.self)
        let first = IndexPath(item: 0, section: 0)

        let opens = lists.map { $0.collection.delegate?.collectionView?($0.collection, canPerformPrimaryActionForItemAt: first) }

        XCTAssertEqual(lists.map(\.modeForTesting), [.multiple, .single])
        XCTAssertEqual(opens, [false, true], "a tap opens only where it changes no selection of many")
    }

    /// A list item's context menu stands as its swipe actions too - its items in order, a destructive one UIKit's
    /// destructive style - and an action swiped to runs the item's handler.
    @MainActor
    func testAnItemsContextMenuStandsAsItsSwipeActions() throws {
        let host = UIKitRuntime.running { MailPage() }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { items.collection.visibleCells.count == 1 }

        let swipe = try XCTUnwrap(items.swipeActionsForTesting("mail"), "the item swipes to its actions")
        XCTAssertEqual(swipe.actions.map(\.title), ["Archive", "Delete"])
        XCTAssertEqual(swipe.actions.map(\.style), [.normal, .destructive])
        swipe.actions[1].handler(swipe.actions[1], items.collection) { _ in }
        host.settle { host.views(UIKitTextView.self).first?.text == "deleted" }

        XCTAssertEqual(host.views(UIKitTextView.self).first?.text, "deleted", "the action ran its handler")
    }

    /// A cell at rest shows the page through it, as every host's list does; a selected one shows the user's
    /// selection in the platform's accent, UIKit's tint, laid over the page.
    @MainActor
    func testACellAtRestHasNoBackgroundOfItsOwn() throws {
        let host = UIKitRuntime.running { ChoosingPage() }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { items.collection.visibleCells.count == 3 }

        let holders = items.collection.visibleCells.sorted { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(holders.count, 3)
        func alpha(_ cell: UICollectionViewCell) -> CGFloat {
            var alpha: CGFloat = 0
            cell.backgroundConfiguration?.resolvedBackgroundColor(for: cell.tintColor)
                .resolvedColor(with: cell.traitCollection).getRed(nil, green: nil, blue: nil, alpha: &alpha)
            return alpha
        }
        XCTAssertGreaterThan(alpha(holders[0]), 0, "the selected item shows the selection")
        XCTAssertEqual(
            holders[0].backgroundConfiguration?.backgroundColor, holders[0].tintColor.withAlphaComponent(0.2),
            "the selection in the accent")
        XCTAssertEqual(alpha(holders[1]), 0, "an item at rest draws a background")
        XCTAssertEqual(alpha(holders[2]), 0, "an item at rest draws a background")
    }

    /// A list in a row stands at a real width: every frame its collection lays out is a number, none NaN - UIKit
    /// says "Invalid frame generated" of each that is not.
    /// A list in a row with no width of its own stands at none, as one in a column stands at no height: UIKit lays
    /// out no frame of no number, and the list says it has no room.
    @MainActor
    func testAListInARowStandsAtNoWidthWithNoFrameOfNoNumber() throws {
        let said = Said()
        Complaints.route(to: { said.complaints.append($0) })
        defer { Complaints.route(to: nil) }
        let host = UIKitRuntime.running {
            HStack {
                ItemsView([1, 2, 3]) { Text("Row \($0)") }
                Text("Beside")
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { host.frame(); return !said.emptyViewports.isEmpty }
        let frames = [items.frame, items.collection.frame] + items.collection.visibleCells.map(\.frame)
        for frame in frames {
            XCTAssertFalse([frame.origin.x, frame.origin.y, frame.width, frame.height].contains { $0.isNaN }, "\(frame)")
        }
        XCTAssertEqual(items.frame.width, 0, "a row gives a list no width of its own")
        XCTAssertEqual(said.emptyViewports.count, 1, "\(said.emptyViewports)")
    }

    /// The user's text size grows while the list stands: its rows stand as tall as their words now are, measured again,
    /// and as tall as before once it comes back.
    @MainActor
    func testRowsStandTallerAsTheUsersTextSizeGrowsWhileTheListStands() throws {
        let host = UIKitRuntime.running {
            ItemsView([1, 2, 3]) { number in
                HStack {
                    Text("\(number)").font(.size(14)).width(90).alignment(vertical: .center)
                    Text("\(number * number)").font(.size(13)).alignment(vertical: .center)
                }
                .spacing(12)
                .padding(horizontal: 14, vertical: 10)
            }
            .width(300).height(400)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { items.collection.visibleCells.count == 3 }
        let window = try XCTUnwrap(items.window)
        let row = { items.collection.visibleCells.map(\.frame.height).min() ?? 0 }
        let standing = row()
        XCTAssertGreaterThan(standing, 0)
        for grown in [true, false] {
            if grown {
                window.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
            } else {
                window.traitOverrides.remove(UITraitPreferredContentSizeCategory.self)
            }
            window.updateTraitsIfNeeded()
            host.settle { grown ? row() > standing * 1.5 : row() == standing }
            if grown {
                XCTAssertGreaterThan(row(), standing * 1.5, "grown")
            } else {
                XCTAssertEqual(row(), standing, "back")
            }
        }
    }

    /// A section added before the others brings its own header, and every other section keeps its own: a section is
    /// known by its name, not its place.
    @MainActor
    func testASectionAddedOnTopBringsItsOwnHeader() throws {
        let days = State(wrappedValue: ["Yesterday"])
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(sections: days.wrappedValue.map { day in
                ItemsSection([day + " note"]) { Text($0) }.id(day).header { Text(day) }
            })
            .width(300).height(400)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        func texts(in view: UIView) -> [String] {
            ((view as? UIKitTextView)?.attributedText?.string).map { [$0] } ?? view.subviews.flatMap(texts)
        }
        func headers() -> [String] {
            items.collection.layoutIfNeeded()
            return items.collection.visibleSupplementaryViews(ofKind: UIKitItemsLayout.header)
                .sorted { $0.frame.minY < $1.frame.minY }.map { texts(in: $0).joined() }
        }
        host.settle { headers() == ["Yesterday"] }

        days.wrappedValue = ["Today", "Yesterday"]
        host.settle { headers() == ["Today", "Yesterday"] }

        XCTAssertEqual(headers(), ["Today", "Yesterday"])
    }

    /// A change to the entries waiting for a turn as the collection asks for a cell in its own layout - a scroll
    /// bringing a row near the end of those built - waits for the cell: the turn the cell's entry asks for renders
    /// it, but the snapshot stands only once the cell is the collection's. Applied inside the request, UIKit ends the
    /// application with "Expected dequeued view to be returned to the collection view".
    @MainActor
    func testEntriesChangedWhileTheCollectionAsksForACellWaitForTheCell() throws {
        let numbers = State(wrappedValue: Array(0..<1_000))
        let host = UIKitRuntime.running {
            ItemsView(numbers.wrappedValue) { Text("Row \($0)").font(.size(14)).padding(10) }
                .width(300).height(500)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let collection = items.collection
        host.settle {
            collection.visibleCells.count > 5
                && collection.visibleCells.allSatisfy { ($0 as? UIKitItemCell)?.holder.shown != nil }
        }

        let lastIdentity = try XCTUnwrap(items.holders.entries.sections.first?.items.last)
        let renders = host.runtime.core.tally.renders
        numbers.wrappedValue = [999] + Array(0..<999)
        collection.setContentOffset(CGPoint(x: 0, y: 600), animated: false)
        collection.layoutIfNeeded()
        XCTAssertGreaterThan(host.runtime.core.tally.renders, renders, "the holders asked for rendered the tree")
        XCTAssertEqual(items.appliedWhileAskingForTesting, 0, "no snapshot while the collection asked for a cell")
        host.settle { collection.visibleCells.contains { ($0 as? UIKitItemCell)?.holder.shown != nil } }
        collection.setContentOffset(.zero, animated: false)
        host.settle {
            collection.layoutIfNeeded()
            return (collection.cellForItem(at: IndexPath(item: 0, section: 0)) as? UIKitItemCell)?.holder.identity == lastIdentity
        }

        let first = collection.cellForItem(at: IndexPath(item: 0, section: 0)) as? UIKitItemCell
        XCTAssertEqual(first?.holder.identity, lastIdentity, "the change stands once the cell is returned")
    }

    /// A scroll the program asks for stands its item though the bars over the list change what it keeps clear while
    /// it glides there - a list in a sheet still coming in, its page's bars first laid out: at the list's end, clear
    /// of the bar at its foot.
    @MainActor
    func testAScrollStandsItsItemThoughTheBarsChangeAsItGlides() throws {
        // Under a heading, so the list is no page's scroller and keeps clear only what the test says.
        let host = UIKitRuntime.running {
            VStack {
                Text("Rows")
                ItemsView(0..<100) { Text("Row \($0)").font(.size(14)).padding(10) }
                    .width(300).height(400)
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { items.collection.visibleCells.count > 5 }

        items.scroll(to: try XCTUnwrap(items.holders.entries.sections.first?.items.last), alignment: .end, answering: nil)
        items.keepClear(Clearance(top: 50, left: 0, bottom: 60, right: 0))
        let collection = items.collection
        let foot = { (collection.layoutAttributesForItem(at: IndexPath(item: 99, section: 0))?.frame.maxY ?? 0)
            - collection.contentOffset.y }
        host.settle { abs(foot() - (collection.bounds.height - 60)) < 1 }

        XCTAssertEqual(foot(), collection.bounds.height - 60, accuracy: 1, "at the list's end, clear of the foot")
    }

    /// A scroll the program asks for as the list is made - before UIKit ever laid it out - stands its item once the
    /// list is laid out: a conversation opening at its last message.
    @MainActor
    func testAScrollAskedAsTheListIsMadeStandsOnceItIsLaidOut() throws {
        let host = UIKitRuntime.running { OpeningAtTheEnd() }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let collection = items.collection
        let foot = { (collection.layoutAttributesForItem(at: IndexPath(item: 99, section: 0))?.frame.maxY ?? 0)
            - collection.contentOffset.y }
        host.settle { abs(foot() - collection.bounds.height) < 1 }

        XCTAssertEqual(foot(), collection.bounds.height, accuracy: 1, "at the list's end")
    }

    /// The item the program scrolled to stands again as the list's room changes, until anything else moves it - a
    /// sheet lays its list out at the screen's size first, where every row fits and the last stands at the top,
    /// then at its own: at the list's end there.
    @MainActor
    func testAnItemScrolledToStandsAgainAsTheListsRoomChanges() throws {
        let tall = State(wrappedValue: 1_000.0)
        let host = UIKitRuntime.running {
            ItemsView(0..<15) { Text("Row \($0)").font(.size(14)).padding(10) }
                .width(300).height(tall.wrappedValue)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let collection = items.collection
        host.settle { collection.visibleCells.count == 15 }
        items.scroll(to: try XCTUnwrap(items.holders.entries.sections.first?.items.last), alignment: .end, answering: nil)
        host.settle { collection.contentOffset.y == 0 }

        tall.wrappedValue = 300
        let foot = { (collection.layoutAttributesForItem(at: IndexPath(item: 14, section: 0))?.frame.maxY ?? 0)
            - collection.contentOffset.y }
        host.settle { collection.bounds.height == 300 && abs(foot() - 300) < 1 }
        XCTAssertEqual(foot(), 300, accuracy: 1, "at the list's end in its room")
    }

    /// A scroll the program asks for to an item that has just come - before the collection laid it out - glides
    /// there once it can stand, a change of the bars over the list on the way included: a message sent slides into
    /// view, never jumps there.
    @MainActor
    func testAScrollToAnItemJustComeGlidesThere() throws {
        let numbers = State(wrappedValue: Array(0..<30))
        let host = UIKitRuntime.running {
            VStack {
                Text("Rows")
                ItemsView(numbers.wrappedValue) { Text("Row \($0)").font(.size(14)).padding(10) }
                    .width(300).height(400)
            }
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let collection = items.collection
        host.settle { collection.visibleCells.count > 5 }
        let start = collection.contentOffset.y

        numbers.wrappedValue.append(30)
        host.runtime.pump.turn()
        items.scroll(to: try XCTUnwrap(items.holders.entries.sections.first?.items.last), alignment: .end, answering: nil)
        items.keepClear(Clearance(top: 0, left: 0, bottom: 40, right: 0))
        collection.layoutIfNeeded()
        // The end as the cells measure it: the layout's estimates give way as the cells take their entries.
        let reach = { collection.contentSize.height + 40 - collection.bounds.height }
        XCTAssertLessThan(collection.contentOffset.y, reach() - 1, "on its way, not there at once (from \(start))")

        host.settle { abs(collection.contentOffset.y - reach()) < 1 }
        XCTAssertEqual(collection.contentOffset.y, reach(), accuracy: 1, "at the new item")
    }

    /// Every row moved one place down travels from where it stood to its new place, never above where it stood, and
    /// the list's header stands throughout: the layout keeps what it measured as the entries change.
    @MainActor
    func testRowsMovedOnePlaceDownTravelStraightUnderTheirHeader() throws {
        let numbers = State(wrappedValue: Array(0..<1_000))
        let host = UIKitRuntime.running {
            ItemsView(numbers.wrappedValue) { Text("Row \($0)").font(.size(14)).padding(10) }
                .header { Text("Rows").font(.size(11)).padding(8) }
                .width(300).height(500)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let collection = items.collection
        func drawn() -> [String: CGFloat] {
            Dictionary(uniqueKeysWithValues: collection.visibleCells.compactMap { cell in
                (cell as? UIKitItemCell)?.holder.identity.map { ($0, (cell.layer.presentation() ?? cell.layer).frame.minY) }
            })
        }
        func header() -> UIKitItemSupplement? {
            collection.visibleSupplementaryViews(ofKind: UIKitItemsLayout.listHeader).first as? UIKitItemSupplement
        }
        host.settle {
            collection.visibleCells.count > 5
                && collection.visibleCells.allSatisfy { ($0 as? UIKitItemCell)?.holder.shown != nil }
        }
        collection.layoutIfNeeded()
        let ids = Array(items.holders.entries.sections.flatMap(\.items).prefix(6))
        XCTAssertEqual(ids.count, 6)
        guard ids.count == 6 else { return }
        let firstRows = Set(ids)
        let stood = drawn().filter { firstRows.contains($0.key) }

        numbers.wrappedValue = [999] + Array(0..<999)
        var astray: [String] = []
        for step in 0..<40 {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.01))
            host.runtime.pump.turn()
            let now = drawn()
            for (row, before) in stood.sorted(by: { $0.key < $1.key }) where (now[row] ?? before) < before - 0.5 {
                astray.append("step \(step): row \(row) drawn at \(now[row]!), above \(before)")
            }
            if header()?.holder.shown == nil { astray.append("step \(step): no header") }
        }

        XCTAssertEqual(astray, [])
        host.settle { drawn()[ids[0]] == stood[ids[1]] }
        XCTAssertEqual(drawn()[ids[0]], stood[ids[1]], "row 0 ends where row 1 stood")
    }

    /// A grid the user left at its end stays there as it grows narrower alone: its items stand in more rows, its height the same.
    func testAGridLeftAtItsEndStaysThereAsItGrowsNarrower() throws {
        let width = State(wrappedValue: 300.0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                ItemsView(Array(0..<60)) { Text("Item \($0)").height(44) }
                    .layout(.grid(minimumItemWidth: 90, spacing: 0))
                    .width(width.wrappedValue).height(220)
            }
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
        host.settle { !list.visibleCells.isEmpty }
        let end = { max(0, list.contentSize.height - list.bounds.height) }
        for _ in 0..<5 {
            list.contentOffset.y = end()
            list.layoutIfNeeded()
        }
        width.wrappedValue = 200
        host.settle { list.bounds.width == 200 && list.contentSize.height > 1200 }
        XCTAssertEqual(list.contentOffset.y, end(), accuracy: 1, "its last row left as it grew narrower")
    }

    /// A list grown a point across its rows stays at the row the user reads: an axis it scrolls no way says nothing of its end.
    func testGrowingAListOnePointDoesNotTakeItToTheLastRow() throws {
        let width = State(wrappedValue: 300.0)
        let host = UIKitRuntime.running(reducesMotion: true) {
            VStack {
                ItemsView(0..<100) { Text("Row \($0)").height(44) }
                    .width(width.wrappedValue).height(220)
            }
        }
        defer { host.finish() }
        let list = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
        host.settle { list.bounds.width == 300 && !list.visibleCells.isEmpty }
        XCTAssertEqual(list.contentOffset.y, 0, accuracy: 1)

        width.wrappedValue = 301
        host.settle { list.bounds.width == 301 }
        for _ in 0..<5 {
            host.layOut()
            host.frame()
        }
        XCTAssertEqual(list.contentOffset.y, 0, accuracy: 1,
                       "the user was reading the first row")
    }

    /// A list the user took to its top by the status bar stays there as its room changes.
    func testScrollingToTopGivesUpTheProgramsItemBeforeAnInsetChanges() throws {
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(0..<100) { Text("Item \($0)").height(40) }
                .width(300).height(300)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        host.settle { !items.collection.visibleCells.isEmpty }
        let id = try XCTUnwrap(items.holders.entries.sections.first?.items[50])
        items.scroll(to: id, alignment: .start, answering: nil)
        host.settle {
            items.collection.contentOffset.y > 0
                && items.holders.scrollTarget == nil
        }
        XCTAssertGreaterThan(items.collection.contentOffset.y, 0)

        items.collection.contentOffset.y = 0
        items.collection.delegate?.scrollViewDidScrollToTop?(items.collection)
        items.collection.layoutIfNeeded()
        items.applyClearance(Clearance(
            top: 0, left: 0, bottom: 40, right: 0))

        XCTAssertEqual(items.collection.contentOffset.y, 0, accuracy: 1,
                       "the inset brought the old destination back")
    }

    /// A HEADER IN SIGHT GROWS DOWN, pushing the rows: a list keeping its place holds the first thing it shows, not the first
    /// row under it.
    func testAHeaderInSightPushesTheKeptRowDown() throws {
        let (records, tall) = (State(wrappedValue: Array(0..<30)), State(wrappedValue: false))
        var reports: [[Int]] = []
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(records.wrappedValue) { Text("Record \($0)").height(40) }
                .header { Rectangle().height(tall.wrappedValue ? 160 : 60) }
                .width(300).height(300)
                .onVisibleItemsChanged { reports.append($0) }
                .preservesScrollPosition(true)
        }
        defer { host.finish() }
        let collection = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
        let row = { collection.layoutAttributesForItem(at: IndexPath(item: 0, section: 0))?.frame.minY }
        host.settle { row() == 60 && reports.last?.first == 0 }
        records.wrappedValue = Array(0..<60)
        for _ in 0..<10 { host.frame() }
        XCTAssertEqual(collection.contentOffset.y, 0)

        tall.wrappedValue = true
        host.settle { row() == 160 }
        for _ in 0..<10 { host.frame() }
        XCTAssertEqual(row(), 160)
        XCTAssertEqual(collection.contentOffset.y, 0, "the header grew out of sight above the list")
    }

    /// A LIST ASKED TO KEEP ITS PLACE NO MORE HOLDS NOTHING.
    func testTurningPreservationOffLetsTheKeptEntryGo() throws {
        let preserving = State(wrappedValue: true)
        let kept = try KeptRow(preserving: preserving)
        defer { kept.host.finish() }
        kept.records.wrappedValue = Array(0..<130)
        kept.host.settle { kept.collection.contentOffset.y == 2017 }
        for _ in 0..<5 { kept.host.frame() }
        XCTAssertEqual(try kept.off(), -17, accuracy: 0.5)

        preserving.wrappedValue = false
        kept.host.runtime.pump.turn()
        for _ in 0..<5 { kept.host.frame() }
        let before = kept.collection.contentOffset.y

        kept.grow(120)
        XCTAssertEqual(kept.collection.contentOffset.y, before, accuracy: 0.5,
                       "the list still held an entry after preservation ended")
    }

    /// A LIST THAT LEFT HOLDS NOTHING as it is drawn on.
    func testAListLeavingLetsItsKeptEntryGo() throws {
        let kept = try KeptRow()
        defer { kept.host.finish() }
        kept.records.wrappedValue = Array(0..<130)
        kept.host.settle { kept.collection.contentOffset.y == 2017 }
        for _ in 0..<5 { kept.host.frame() }
        XCTAssertEqual(try kept.off(), -17, accuracy: 0.5)

        let list = try XCTUnwrap(
            kept.host.runtime.tree.root?.first(type: .itemsView))
        list.deactivate()
        let before = kept.collection.contentOffset.y
        kept.grow(120)

        XCTAssertEqual(kept.collection.contentOffset.y, before, accuracy: 0.5,
                       "the departing list still corrected its kept entry")
    }

    /// Day `day` of forty rows, each taller than UIKit's estimate, under its heading.
    private static func day(_ day: Int, footed: Bool) -> ItemsSection<Int> {
        let rows = ItemsSection(Array(day * 40..<(day + 1) * 40)) { Text("Record \($0)").height(80) }
            .id(day)
            .header { Text("Day \(day)") }
        return footed ? rows.footer { Text("Loading") } : rows
    }

    /// A GROUP, OR A GROUP'S FOOTER, THAT COMES AFTER WHAT IS READ LEAVES IT WHERE IT IS, though the layout forgets what it measured.
    func testAGroupAddedAtTheEndLeavesWhatIsReadWhereItIs() throws {
        for still in [true, false] {
            let (days, loading) = (State(wrappedValue: [0, 1, 2]), State(wrappedValue: false))
            var reports: [[Int]] = []
            let host = UIKitRuntime.running(reducesMotion: still) {
                ItemsView(sections: days.wrappedValue.map { Self.day($0, footed: loading.wrappedValue && $0 == 2) })
                    .width(300).height(300)
                    .onVisibleItemsChanged { reports.append($0) }
                    .preservesScrollPosition(true)
            }
            defer { host.finish() }
            let list = try XCTUnwrap(host.views(UIKitItemsView.self).first).collection
            host.settle { reports.last?.first == 0 }
            for step in 1...30 {
                list.contentOffset.y = Double(step) * 80
                list.layoutIfNeeded()
                host.frame()
            }
            for change in ["a footer", "a day"] {
                let read = try XCTUnwrap(reports.last?.first)
                XCTAssertGreaterThan(read, 10)
                if change == "a day" { days.wrappedValue.append(3) } else { loading.wrappedValue = true }
                host.runtime.pump.turn()
                if !still { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.5)) }
                for _ in 0..<20 {
                    host.frame()
                    list.layoutIfNeeded()
                }
                XCTAssertEqual(reports.last?.first, read, "\(change) at the end moved what was read, motion reduced \(still)")
            }
        }
    }

    /// A SLOW HAND MOVES THE LIST TOO: steps of a pixel add up, and the kept row lets the list go.
    func testASlowHandTakesTheListFromAKeptRow() throws {
        let kept = try KeptRow()
        defer { kept.host.finish() }
        kept.records.wrappedValue = Array(0..<130)
        kept.host.settle { kept.collection.contentOffset.y == 2017 }
        for _ in 0..<5 { kept.host.frame() }

        // The finger was down as the records came: no drag begins again.
        let pixel = 1 / kept.collection.traitCollection.displayScale
        for _ in 0..<20 {
            kept.collection.contentOffset.y += pixel
            kept.collection.layoutIfNeeded()
        }
        XCTAssertEqual(kept.collection.contentOffset.y, 2017 + 20 * pixel, accuracy: 0.5, "the kept row took the hand's way back")
    }

    /// A HAND'S MOVE AFTER THE FIRST CORRECTION ENDS THE WHOLE RETURN: the row is neither held nor brought back.
    func testAMoveAfterTheFirstCorrectionEndsBothHolds() throws {
        let kept = try KeptRow()
        defer { kept.host.finish() }

        let items = try XCTUnwrap(kept.host.views(UIKitItemsView.self).first)
        let list = kept.collection
        let bring = try XCTUnwrap(items.holders.bringItem)
        let hold = try XCTUnwrap(items.holders.keptEntryStands)
        var brings = 0
        var taken: CGFloat?

        items.holders.bringItem = { identity in
            brings += 1
            bring(identity)
        }
        items.holders.keptEntryStands = { identity in
            hold(identity)
            guard identity != nil, brings == 1, taken == nil else { return }

            // Between the first bring and the next report, with the same
            // finger down and no change of the layout's measurements.
            let next = list.contentOffset.y + 160
            taken = next
            list.contentOffset.y = next
            list.setNeedsLayout()
            list.layoutIfNeeded()
        }

        items.scrollViewWillBeginDragging(list)
        kept.records.wrappedValue = Array(0..<130)
        kept.host.settle { taken != nil }
        let position = try XCTUnwrap(taken, "the first bring was exercised")

        for _ in 0..<20 {
            kept.host.runtime.pump.turn()
            list.layoutIfNeeded()
            kept.host.frame()
            kept.host.runtime.tree.reportFrameSets()
        }

        XCTAssertEqual(brings, 1, "the discarded row was brought back")
        XCTAssertEqual(list.contentOffset.y, position, accuracy: 0.5,
                       "the common correction took the hand's movement back")
    }

    /// A LIST THAT KEEPS ITS PLACE NO MORE HOLDS NOTHING as a group comes in the same change.
    func testAGroupComingAsPreservationEndsLeavesNoHold() throws {
        let count = State(wrappedValue: 1)
        let host = UIKitRuntime.running(reducesMotion: true) {
            ItemsView(sections: (0..<count.wrappedValue).map { day in
                ItemsSection(Array(day * 80..<(day + 1) * 80)) { Text("Row \($0)").height(40) }.id(day)
            })
                .width(300).height(120)
                .preservesScrollPosition(count.wrappedValue == 1)
        }
        defer { host.finish() }
        let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
        let list = items.collection
        var extra = 0.0
        let layout = UICollectionViewCompositionalLayout { section, _ in
            let size = NSCollectionLayoutSize(
                widthDimension: .fractionalWidth(1), heightDimension: .absolute(40))
            let group = NSCollectionLayoutGroup.vertical(
                layoutSize: size, subitems: [NSCollectionLayoutItem(layoutSize: size)])
            let result = NSCollectionLayoutSection(group: group)
            result.contentInsets.top = section == 0 ? extra : 0
            return result
        }
        list.setCollectionViewLayout(layout, animated: false)
        host.settle { !list.visibleCells.isEmpty }
        list.contentOffset.y = 417
        list.layoutIfNeeded()
        for _ in 0..<5 { host.frame() }

        count.wrappedValue = 2
        host.settle { list.numberOfSections == 2 }
        for _ in 0..<5 { host.frame() }
        XCTAssertFalse(items.holders.keepsPlace)
        let before = list.contentOffset.y

        extra = 120
        layout.invalidateLayout()
        list.layoutIfNeeded()
        XCTAssertEqual(list.contentOffset.y, before, accuracy: 0.5,
                       "adding a group rearmed preservation")
    }

    /// OLDER RECORDS FETCHED BY A PULL GO IN ABOVE WHAT WAS READ, which stands where it stood under the spinner: the spinner's room,
    /// given back as the row is on its way, is no move of the user's.
    func testRecordsFetchedByAPullLeaveWhatWasReadInSight() throws {
        for (still, together) in [(true, true), (true, false), (false, true), (false, false)] {
            let (records, refreshing) = (State(wrappedValue: Array(50..<130)), State(wrappedValue: false))
            var reports: [[Int]] = []
            let host = UIKitRuntime.running(reducesMotion: still) {
                ItemsView(records.wrappedValue) { Text("Record \($0)").height(40) }
                    .onRefreshRequested {}
                    .isRefreshing(refreshing.projectedValue)
                    .width(300).height(240)
                    .onVisibleItemsChanged { reports.append($0) }
                    .preservesScrollPosition(true)
            }
            defer { host.finish() }
            let items = try XCTUnwrap(host.views(UIKitItemsView.self).first)
            let list = items.collection
            host.settle { reports.last?.first == 50 }
            let control = try XCTUnwrap(list.refreshControl)

            // The user pulls: the spinner stands over the first record, and the finger is gone as the records come.
            items.scrollViewWillBeginDragging(list)
            refreshing.wrappedValue = true
            control.beginRefreshing()
            list.setContentOffset(CGPoint(x: 0, y: -list.adjustedContentInset.top), animated: false)
            for _ in 0..<10 { host.frame() }
            func stands(_ record: Int) throws -> CGFloat {
                let path = IndexPath(item: record - records.wrappedValue[0], section: 0)
                return try XCTUnwrap(list.layoutAttributesForItem(at: path)).frame.minY - list.contentOffset.y
            }
            let stood = try stands(50)
            XCTAssertGreaterThan(stood, 40, "under the spinner")
            records.wrappedValue = Array(20..<130)
            if !together { host.frame() }
            refreshing.wrappedValue = false
            for _ in 0..<60 { host.frame() }
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.6))
            for _ in 0..<20 { host.frame() }

            XCTAssertFalse(control.isRefreshing)
            XCTAssertEqual(try stands(50), stood, accuracy: 1, "the record read, motion reduced \(still), one change \(together)")
        }
    }

    /// A BAR COMING OVER THE LIST AS A ROW IS ON ITS WAY BACK is no move of the user's.
    func testAClearanceAfterTheFirstBringIsNoUsersMove() throws {
        let kept = try KeptRow()
        defer { kept.host.finish() }

        let items = try XCTUnwrap(kept.host.views(UIKitItemsView.self).first)
        let list = kept.collection
        let hold = try XCTUnwrap(items.holders.keptEntryStands)
        var changed = false
        var abandoned = false

        items.holders.keptEntryStands = { identity in
            hold(identity)
            guard identity != nil else {
                if changed { abandoned = true }
                return
            }
            guard !changed else { return }
            changed = true
            items.applyClearance(Clearance(
                top: 24, left: 0, bottom: 0, right: 0))
            list.setNeedsLayout()
            list.layoutIfNeeded()
        }

        kept.records.wrappedValue = Array(0..<130)
        kept.host.settle { changed }
        XCTAssertTrue(changed, "the first correction was exercised")
        XCTAssertFalse(abandoned,
                       "the bar's clearance was heard as a user's scroll")
    }
}
